-------------------------------- MODULE Sync --------------------------------
(***************************************************************************)
(* Offline-Sync von Gainer als kleines, nebenläufiges Modell.             *)
(*                                                                         *)
(* Akteure: Geräte (Clients) mit Outbox und lokalem Stand, der Server mit  *)
(* Versionen je Ressource, Änderungsfeed, Quittungen und Schreibgerät,     *)
(* der verbundene Assistent (Serverschreiben ohne Ursprungsmutation) und   *)
(* ein unzuverlässiges Netz (verlorene Antworten, späte Duplikate).        *)
(*                                                                         *)
(* Nutzlasten sind abstrahiert: Jede fachliche Änderung erzeugt ein        *)
(* eindeutiges Token. Der Inhalt einer Ressource ist die Menge ihrer       *)
(* Tokens. So lässt sich prüfen, ob eine Änderung still verloren geht.     *)
(*                                                                         *)
(* Zuordnung jeder Aktion zum Code: formal/sync/README.md.                 *)
(***************************************************************************)
EXTENDS Naturals, Sequences, FiniteSets

CONSTANTS
    Clients,          \* Installationen eines Kontos
    FirstWriter,      \* anfängliches Schreibgerät
    Srv,              \* Herkunft serverseitiger Batches (Assistent)
    Res,              \* Ressourcen
    InitLive,         \* Ressourcen, die anfangs auf dem Server in Version 1 liegen und gezogen sind
    Full,             \* Typen in forceableAggregateTypes: Body = Arbeitskopie
    RP, RC,           \* Eltern (eigene Übung) und Kind (Training), falls beide in Res
    NoRes, NoMid,
    MaxEditsWriter, MaxEditsOther, MaxForeign, ForeignDeletes,
    MaxLost, MaxLate, MaxHandovers, MaxTakeovers, MaxResolutions,
    \* Schutzmechanismen des Codes. TRUE = wie im Code; FALSE = Mutation für die Gegenprobe.
    CheckBase,             \* Handler prüfen die Basisversion
    CheckWriter,           \* nur das Schreibgerät darf senden (inactive_client)
    ReplayById,            \* Quittung je Mutation-ID (Wiederholung ohne Wirkung)
    OwnOnlyRebase,         \* stale_base_version nennt die Version nur, wenn alle neueren eigene sind
    RebaseNeedsPull,       \* nach "Übernehmen" erst nach vollständigem Pull aufsetzen
    CoalesceUnsentOnly,    \* nur nie gesendete Einträge zusammenfassen
    SeparateDeltaEntries,  \* Typen außerhalb von Full warten je Änderung einzeln
    AwaitReferences,       \* Verweis auf unbestätigte Anlage wartet, statt Konflikt
    AdvanceBase,           \* eigene Bestätigung hebt die Basis des nächsten Eintrags
    FreezeDuringHandover,  \* während einer Übergabe nimmt der Server nichts an
    OwnTombstoneIsOwn,     \* FALSE = Code: eigene Löschung mit wartender Zeile wird Konflikt
    OwnBatchAdoptsServer   \* FALSE = Code: eigener Batch mit wartender Zeile behält die Arbeitskopie

VARIABLES
    \* Server
    sSt,        \* Zustand je Ressource: "none", "live", "gone"
    sVer,       \* Version je Ressource
    sVal,       \* Inhalt je Ressource (Tokenmenge)
    feed,       \* Änderungsfeed; Revision = Index
    rcpt,       \* Quittungen verarbeiteter Mutationen (ProcessedMutation)
    writer,     \* UserSyncState.ActiveClientId
    hoReq,      \* UserSyncState.HandoverRequired
    ho,         \* laufende Übergabe
    \* Geräte
    ob,         \* Outbox je Gerät und Ressource (Reihenfolge = Sequenz)
    loc,        \* lokaler Stand je Gerät und Ressource
    cur,        \* Pull-Cursor je Gerät
    cfl,        \* Konfliktliste je Gerät
    rbg,        \* zuletzt versuchte Aufsetz-Version je Ressource (auto-rebase:…)
    hlg,        \* Schleifenschutz der Selbstheilung (auto-heal:…)
    needsPull,  \* auto-rebase:needs-pull
    frozen,     \* lokale Schreibsperre der Übergabequelle
    \* Netz und Hilfsvariablen für Eigenschaften
    sent,       \* gesendete Anfragen (für späte Duplikate)
    born,       \* vergebene Ressourcen-IDs
    made,       \* alle erzeugten Tokens mit Ressource
    discarded,  \* Tokens, die ein Nutzer bewusst verworfen hat
    wrote,      \* Akteure, deren Schreiben je Ressource angewendet wurde
    bad,        \* verletzte Verlaufseigenschaften
    cnt         \* Zähler für die Schranken

srvVars == <<sSt, sVer, sVal, feed, rcpt, wrote, bad>>
hoVars == <<writer, hoReq, ho>>
devVars == <<ob, loc, cur, cfl, rbg, hlg, needsPull, frozen>>
vars == <<srvVars, hoVars, devVars, sent, born, made, discarded, cnt>>

-----------------------------------------------------------------------------
(* Hilfsdefinitionen *)

Parent(r) == IF r = RC /\ RP \in Res THEN RP ELSE NoRes
Budget(c) == IF c = FirstWriter THEN MaxEditsWriter ELSE MaxEditsOther

\* kd markiert den bekannten Befund "own_batch_keeps_work" (README, Befunde).
EmptyLoc == [ex |-> FALSE, sv |-> 0, snap |-> {}, work |-> {}, del |-> FALSE, tomb |-> FALSE, kd |-> FALSE]

Entry(mid, op, base, body, dep) ==
    [mid |-> mid, op |-> op, base |-> base, body |-> body,
     st |-> "pending", claimed |-> FALSE, dep |-> dep, err |-> "none"]

LastMid(q) == IF q = <<>> THEN NoMid ELSE q[Len(q)].mid
NextMid(c) == <<c, cnt.mid[c] + 1>>
Bodies(q) == UNION {q[i].body : i \in DOMAIN q}

\* _neverClaimed: weder geclaimt noch gesendet, ohne Versuch und Fehler
NeverClaimed(e) == e.st = "pending" /\ ~e.claimed

\* _unconfirmedCreates: Anlage, die der Server noch nicht bestätigt hat
Unconfirmed(c, r) ==
    \E i \in DOMAIN ob[c][r] : ob[c][r][i].op = "create" /\ ob[c][r][i].st # "clean"

\* _awaitsReference
AwaitsRef(c, r) == AwaitReferences /\ Parent(r) # NoRes /\ Unconfirmed(c, Parent(r))

HasConflict(c, r) == \E k \in cfl[c] : k.r = r
DropConflicts(c, r) == {k \in cfl[c] : k.r # r}
Permanent(c, r) == \E k \in cfl[c] : k.r = r /\ k.code = "ref"

Conflict(r, mid, code, foreign, base, known, pp, cause) ==
    [r |-> r, mid |-> mid, code |-> code, foreign |-> foreign,
     base |-> base, known |-> known, pp |-> pp, cause |-> cause]

Deleted(r) == sSt[r] # "live" /\ \E i \in DOMAIN feed : feed[i].res = r /\ feed[i].tomb

-----------------------------------------------------------------------------
(* Server: SyncMutationProcessor.ProcessAsync und die Handler *)

Content(m) == [r |-> m.r, op |-> m.op, base |-> m.base, body |-> m.body, dep |-> m.dep]
Processed(mid) == \E p \in rcpt : p.mid = mid
Outc(code) == [code |-> code, named |-> FALSE, ver |-> 0, gone |-> FALSE]

\* NewerVersionsAreOwnAsync: alle Versionen über der Basis stammen von Mutationen dieses Geräts
OwnAbove(m) ==
    LET idx == {i \in DOMAIN feed : feed[i].res = m.r /\ feed[i].ver > m.base}
        own(o) == \E p \in rcpt : p.mid = o /\ p.c = m.c
    IN /\ idx # {}
       /\ \A i \in idx : IF feed[i].origin = Srv THEN ~OwnOnlyRebase ELSE own(feed[i].origin)

\* StaleBaseVersionAsync: Version nennen oder nicht
Stale(m) ==
    LET idx == {i \in DOMAIN feed : feed[i].res = m.r}
    IN IF idx = {} THEN Outc("stale")
       ELSE LET top == CHOOSE i \in idx : \A j \in idx : feed[j].ver <= feed[i].ver
            IN IF feed[top].ver > m.base /\ ~OwnAbove(m)
               THEN Outc("stale")
               ELSE [code |-> "stale", named |-> TRUE, ver |-> feed[top].ver, gone |-> feed[top].tomb]

RefMissing(m) == Parent(m.r) # NoRes /\ m.op # "delete" /\ sSt[Parent(m.r)] # "live"

DomainOutcome(m) ==
    CASE m.op = "create" ->
            IF sSt[m.r] # "none" THEN Stale(m)
            ELSE IF RefMissing(m) THEN Outc("ref") ELSE Outc("ok")
      [] m.op = "update" ->
            IF sSt[m.r] # "live" THEN Outc("notfound")
            ELSE IF CheckBase /\ sVer[m.r] # m.base THEN Stale(m)
            ELSE IF RefMissing(m) THEN Outc("ref") ELSE Outc("ok")
      [] OTHER ->
            IF sSt[m.r] # "live" THEN Outc("notfound")
            ELSE IF CheckBase /\ sVer[m.r] # m.base THEN Stale(m)
            ELSE Outc("ok")

Outcome(m) ==
    IF ReplayById /\ Processed(m.mid)
    THEN IF \E p \in rcpt : p.mid = m.mid /\ p.content = Content(m)
         THEN Outc("replay") ELSE Outc("reused")
    ELSE IF FreezeDuringHandover /\ ho.st = "pending" THEN Outc("hoip")
    ELSE IF CheckWriter /\ writer # m.c THEN Outc("inactive")
    ELSE IF m.dep # NoMid /\ ~Processed(m.dep) THEN Outc("dep")
    ELSE DomainOutcome(m)

\* Anwenden: Handler + SyncChangeFeedWriter.Append + Quittung, eine Transaktion
ApplyOk(m) ==
    LET r == m.r
        creates == sSt[r] # "live"
        nv == IF creates THEN 1 ELSE sVer[r] + 1
        nval == IF m.op = "delete" THEN {}
                ELSE IF r \in Full \/ creates THEN m.body
                ELSE sVal[r] \cup m.body
        baseBad == ~creates /\ m.base # sVer[r]
        lost == /\ m.op = "update" /\ r \in Full /\ ~creates
                /\ ~((sVal[r] \ m.body) \subseteq discarded)
    IN /\ sSt' = [sSt EXCEPT ![r] = IF m.op = "delete" THEN "gone" ELSE "live"]
       /\ sVer' = [sVer EXCEPT ![r] = nv]
       /\ sVal' = [sVal EXCEPT ![r] = nval]
       /\ feed' = Append(feed, [res |-> r, ver |-> nv, tomb |-> m.op = "delete",
                                origin |-> m.mid, val |-> nval])
       /\ rcpt' = rcpt \cup {[mid |-> m.mid, c |-> m.c, content |-> Content(m)]}
       /\ wrote' = [wrote EXCEPT ![r] = @ \cup {m.c}]
       /\ bad' = bad \cup (IF baseBad THEN {"base"} ELSE {})
                     \cup (IF writer # m.c THEN {"writer"} ELSE {})
                     \cup (IF lost THEN {"lost"} ELSE {})

SrvEffect(m, o) == IF o.code = "ok" THEN ApplyOk(m) ELSE UNCHANGED srvVars

-----------------------------------------------------------------------------
(* Gerät: lokale Änderungen (LocalSyncStore.commitMutation, _coalescingTail) *)

CanEdit(c) == cnt.ed[c] < Budget(c) /\ ~frozen[c]
Tok(c) == <<c, cnt.ed[c] + 1>>

Create(c, r) ==
    /\ CanEdit(c)
    /\ r \notin born
    /\ Parent(r) # NoRes => (loc[c][Parent(r)].ex /\ ~loc[c][Parent(r)].del)
    /\ LET t == Tok(c) IN
       /\ loc' = [loc EXCEPT ![c][r] = [EmptyLoc EXCEPT !.ex = TRUE, !.work = {t}]]
       /\ ob' = [ob EXCEPT ![c][r] = Append(@, Entry(NextMid(c), "create", 0, {t}, LastMid(@)))]
       /\ made' = made \cup {<<t, r>>}
    /\ born' = born \cup {r}
    /\ cnt' = [cnt EXCEPT !.ed[c] = @ + 1, !.mid[c] = @ + 1]
    /\ UNCHANGED <<srvVars, hoVars, cur, cfl, rbg, hlg, needsPull, frozen, sent, discarded>>

\* Ein wartender Stand je Ressource: nur in den letzten, nie gesendeten Eintrag
CanCoalesce(q, r) ==
    /\ q # <<>>
    /\ q[Len(q)].op \in {"create", "update"}
    /\ IF CoalesceUnsentOnly THEN NeverClaimed(q[Len(q)]) ELSE q[Len(q)].st = "pending"
    /\ r \in Full \/ ~SeparateDeltaEntries

Update(c, r) ==
    /\ CanEdit(c)
    /\ loc[c][r].ex /\ ~loc[c][r].del
    /\ LET t == Tok(c)
           L == loc[c][r]
           q == ob[c][r]
           w == L.work \cup {t}
           body == IF r \in Full THEN w ELSE {t}
       IN /\ loc' = [loc EXCEPT ![c][r].work = w]
          /\ made' = made \cup {<<t, r>>}
          /\ IF CanCoalesce(q, r)
             THEN /\ ob' = [ob EXCEPT ![c][r][Len(q)].body = body]
                  /\ cnt' = [cnt EXCEPT !.ed[c] = @ + 1]
             ELSE /\ ob' = [ob EXCEPT ![c][r] = Append(@, Entry(NextMid(c), "update", L.sv, body, LastMid(@)))]
                  /\ cnt' = [cnt EXCEPT !.ed[c] = @ + 1, !.mid[c] = @ + 1]
    /\ UNCHANGED <<srvVars, hoVars, cur, cfl, rbg, hlg, needsPull, frozen, sent, born, discarded>>

Delete(c, r) ==
    /\ CanEdit(c)
    /\ r \in Full
    /\ loc[c][r].ex /\ ~loc[c][r].del
    /\ LET L == loc[c][r]
           q == ob[c][r]
       IN IF q # <<>> /\ NeverClaimed(q[Len(q)]) /\ q[Len(q)].op = "create"
          THEN \* angelegt und gelöscht: beide entfallen, der Server erfährt nichts
               /\ ob' = [ob EXCEPT ![c][r] = SubSeq(q, 1, Len(q) - 1)]
               /\ loc' = [loc EXCEPT ![c][r] = IF Len(q) = 1 THEN EmptyLoc ELSE [L EXCEPT !.del = TRUE]]
               /\ discarded' = discarded \cup L.work
               /\ cnt' = [cnt EXCEPT !.ed[c] = @ + 1]
          ELSE IF q # <<>> /\ NeverClaimed(q[Len(q)]) /\ q[Len(q)].op = "update"
          THEN \* Änderung und Löschung: Löschung mit der Basis des Wartenden
               /\ ob' = [ob EXCEPT ![c][r][Len(q)].op = "delete"]
               /\ loc' = [loc EXCEPT ![c][r].del = TRUE]
               /\ discarded' = discarded
               /\ cnt' = [cnt EXCEPT !.ed[c] = @ + 1]
          ELSE /\ ob' = [ob EXCEPT ![c][r] = Append(@, Entry(NextMid(c), "delete", L.sv, L.work, LastMid(@)))]
               /\ loc' = [loc EXCEPT ![c][r].del = TRUE]
               /\ discarded' = discarded
               /\ cnt' = [cnt EXCEPT !.ed[c] = @ + 1, !.mid[c] = @ + 1]
    /\ UNCHANGED <<srvVars, hoVars, cur, cfl, rbg, hlg, needsPull, frozen, sent, born, made>>

-----------------------------------------------------------------------------
(* Gerät: Wiedereinreihen (LocalConflictRecovery._requeueLocalState)       *)
(* Ersetzt alle Zeilen der Ressource durch eine mit dem lokalen Stand.      *)

Requeue(c, r, b, extra, res) ==
    LET L == loc[c][r]
        q == ob[c][r]
        deleted == L.del \/ (q # <<>> /\ q[Len(q)].op = "delete")
        op == IF deleted THEN "delete" ELSE IF b = 0 THEN "create" ELSE "update"
    IN IF deleted /\ b = 0
       THEN /\ ob' = [ob EXCEPT ![c][r] = <<>>]
            /\ loc' = [loc EXCEPT ![c][r] = EmptyLoc]
            /\ discarded' = discarded \cup extra \cup L.work \cup Bodies(q)
            /\ cnt' = [cnt EXCEPT !.res = @ + res]
       ELSE /\ ob' = [ob EXCEPT ![c][r] = <<Entry(NextMid(c), op, b, L.work, NoMid)>>]
            /\ loc' = loc
            /\ discarded' = discarded \cup extra
            /\ cnt' = [cnt EXCEPT !.mid[c] = @ + 1, !.res = @ + res]

\* Lokal gelöscht und dem Server unbekannt: discardLocalResource
DiscardLocal(c, r) ==
    /\ ob' = [ob EXCEPT ![c][r] = <<>>]
    /\ loc' = [loc EXCEPT ![c][r] = EmptyLoc]
    /\ discarded' = discarded \cup loc[c][r].work \cup Bodies(ob[c][r])
    /\ cfl' = [cfl EXCEPT ![c] = DropConflicts(c, r)]

-----------------------------------------------------------------------------
(* Gerät: Push (SyncRepository._pushOne, _handlePushError, _tryAutoHeal)    *)

RecordConflict(c, r, e, code) ==
    /\ ob' = [ob EXCEPT ![c][r][1].st = "conflict", ![c][r][1].claimed = TRUE, ![c][r][1].err = code]
    /\ cfl' = [cfl EXCEPT ![c] = @ \cup
                {Conflict(r, e.mid, code, FALSE, e.base, loc[c][r].sv,
                          Parent(r) # NoRes /\ Unconfirmed(c, Parent(r)), "push")}]
    /\ UNCHANGED <<loc, rbg, hlg, discarded, cnt>>

HealOrConflict(c, r, e, o) ==
    LET L == loc[c][r]
        q == ob[c][r]
        deleted == L.del \/ q[Len(q)].op = "delete"
        canHeal == r \in Full /\ L.ex /\ ~L.tomb
        rebase == /\ o.code = "stale" /\ o.named /\ ~o.gone
                  /\ ~(RebaseNeedsPull /\ needsPull[c])
                  /\ o.ver > L.sv
                  /\ rbg[c][r] # o.ver
        newer == Len(q) > 1 \/ L.work # e.body
    IN CASE canHeal /\ rebase ->
              \* _rebaseOnServerVersion
              /\ Requeue(c, r, o.ver, {}, 0)
              /\ rbg' = [rbg EXCEPT ![c][r] = o.ver]
              /\ cfl' = [cfl EXCEPT ![c] = DropConflicts(c, r)]
              /\ UNCHANGED hlg
         [] canHeal /\ deleted /\ L.sv = 0 /\ ~o.named ->
              /\ DiscardLocal(c, r)
              /\ UNCHANGED <<rbg, hlg, cnt>>
         [] canHeal /\ o.code = "ref" /\ AwaitReferences
                    /\ Parent(r) # NoRes /\ Unconfirmed(c, Parent(r)) ->
              \* Verweis auf unbestätigte Anlage: warten, kein Konflikt
              /\ ob' = [ob EXCEPT ![c][r][1].claimed = TRUE]
              /\ UNCHANGED <<loc, cfl, rbg, hlg, discarded, cnt>>
         [] canHeal /\ o.code # "stale" /\ newer /\ <<r, o.code>> \notin hlg[c] ->
              \* _requeueIfNewer
              /\ Requeue(c, r, L.sv, {}, 0)
              /\ hlg' = [hlg EXCEPT ![c] = @ \cup {<<r, o.code>>}]
              /\ cfl' = [cfl EXCEPT ![c] = DropConflicts(c, r)]
              /\ UNCHANGED rbg
         [] OTHER -> RecordConflict(c, r, e, o.code)

ClientOutcome(c, r, e, o) ==
    CASE o.code \in {"ok", "replay"} ->
            /\ ob' = [ob EXCEPT ![c][r][1].st = "clean", ![c][r][1].claimed = TRUE]
            /\ hlg' = [hlg EXCEPT ![c] = {g \in @ : g[1] # r}]
            /\ UNCHANGED <<loc, cfl, rbg, discarded, cnt>>
      [] o.code \in {"hoip", "inactive"} ->
            \* Wiederholung später (Backoff bzw. Status inactiveClient)
            /\ ob' = [ob EXCEPT ![c][r][1].claimed = TRUE]
            /\ UNCHANGED <<loc, cfl, rbg, hlg, discarded, cnt>>
      [] o.code \in {"ref", "notfound", "stale"} -> HealOrConflict(c, r, e, o)
      [] OTHER -> RecordConflict(c, r, e, o.code)

Push(c, r) ==
    /\ ob[c][r] # <<>>
    /\ ob[c][r][1].st = "pending"      \* _oldestReadyPerAggregate
    /\ ~AwaitsRef(c, r)
    /\ LET e == ob[c][r][1]
           m == [mid |-> e.mid, c |-> c, r |-> r, op |-> e.op, base |-> e.base,
                 body |-> e.body, dep |-> e.dep]
           o == Outcome(m)
       IN /\ SrvEffect(m, o)
          /\ sent' = IF MaxLate > 0 THEN sent \cup {m} ELSE sent
          /\ \/ /\ cnt.lost < MaxLost
                \* Antwort geht verloren (Timeout, 5xx): Eintrag bleibt wartend
                /\ ob' = [ob EXCEPT ![c][r][1].claimed = TRUE]
                /\ cnt' = [cnt EXCEPT !.lost = @ + 1]
                /\ UNCHANGED <<loc, cfl, rbg, hlg, discarded>>
             \/ ClientOutcome(c, r, e, o)
    /\ UNCHANGED <<hoVars, cur, needsPull, frozen, born, made>>

\* Spätes Duplikat einer früher gesendeten Anfrage; die Antwort erreicht niemanden
Late ==
    /\ cnt.late < MaxLate
    /\ \E m \in sent :
          /\ SrvEffect(m, Outcome(m))
          /\ cnt' = [cnt EXCEPT !.late = @ + 1]
    /\ UNCHANGED <<hoVars, devVars, sent, born, made, discarded>>

-----------------------------------------------------------------------------
(* Gerät: Pull (SyncRepository._pullAll, _applyBatch)                      *)

\* _advanceNextMutationBase: erste andere Zeile der Ressource erhält die neue Version
Advance(q, origin, v) ==
    LET idx == {i \in DOMAIN q : q[i].mid # origin}
    IN IF ~AdvanceBase \/ idx = {} THEN q
       ELSE LET i0 == CHOOSE i \in idx : \A j \in idx : i <= j
            IN [q EXCEPT ![i0].base = v]

WithoutOrigin(q, origin) == SelectSeq(q, LAMBDA e : e.mid # origin)
MarkConflict(q, err) ==
    [i \in DOMAIN q |-> IF q[i].st # "clean" THEN [q[i] EXCEPT !.st = "conflict", !.err = err] ELSE q[i]]

\* _applyTombstone (ohne neu speicherbare Typen wie den Rhythmus)
PullTomb(c, b, r, q, L, own, pend) ==
    IF pend # <<>> /\ ~(OwnTombstoneIsOwn /\ own)
    THEN /\ loc' = [loc EXCEPT ![c][r] = [L EXCEPT !.sv = 0, !.snap = {}, !.tomb = TRUE]]
         /\ ob' = [ob EXCEPT ![c][r] = WithoutOrigin(MarkConflict(q, "srvdel"), b.origin)]
         /\ cfl' = [cfl EXCEPT ![c] = @ \cup
                     {Conflict(r, pend[1].mid, "srvdel", TRUE, 0, 0, FALSE,
                               IF own THEN "own_tombstone" ELSE "pull")}]
         /\ UNCHANGED cnt
    ELSE /\ loc' = [loc EXCEPT ![c][r] = [EmptyLoc EXCEPT !.tomb = TRUE]]
         /\ ob' = [ob EXCEPT ![c][r] = WithoutOrigin(q, b.origin)]
         /\ UNCHANGED <<cfl, cnt>>

\* _applyUpsert mit mergeForeignChange und _conflictOnForeignChange
PullUpsert(c, b, r, q, L, own, pend) ==
    LET flagged == {IF k.r = r /\ k.code = "stale" /\ ~own THEN [k EXCEPT !.foreign = TRUE] ELSE k
                     : k \in cfl[c]}
        mergeable ==
            /\ ~own /\ pend # <<>> /\ L.ex
            /\ L.sv # 0 /\ b.ver > L.sv /\ ~L.del
            /\ q[1].base = L.sv
            /\ \A i \in DOMAIN q :
                  /\ q[i].op = "update"
                  /\ NeverClaimed(q[i]) \/ (q[i].st = "conflict" /\ q[i].err = "stale")
            /\ \A k \in cfl[c] : k.r = r => k.code = "stale"
        merged == L.work \cup b.val
        mergedBody == IF r \in Full THEN merged ELSE Bodies(q)
        fConflict == /\ ~own /\ b.ver > pend[1].base
                     /\ ~\E i \in DOMAIN pend : pend[i].st = "conflict"
        serverEnv == [ex |-> TRUE, sv |-> b.ver, snap |-> b.val, work |-> b.val,
                      del |-> FALSE, tomb |-> FALSE, kd |-> FALSE]
        q2 == WithoutOrigin(IF own THEN Advance(q, b.origin, b.ver) ELSE q, b.origin)
    IN \/ \* Drei-Wege-Merge gelingt
          /\ mergeable
          /\ cfl' = [cfl EXCEPT ![c] = DropConflicts(c, r)]
          /\ IF L.work \subseteq b.val
             THEN \* beide Seiten gleich: nichts mehr zu senden (_dropWaiting)
                  /\ ob' = [ob EXCEPT ![c][r] = <<>>]
                  /\ loc' = [loc EXCEPT ![c][r] = serverEnv]
                  /\ UNCHANGED cnt
             ELSE \* _replaceWaiting: ein Eintrag auf der gezogenen Version, neue ID
                  /\ ob' = [ob EXCEPT ![c][r] = <<Entry(NextMid(c), "update", b.ver, mergedBody, NoMid)>>]
                  /\ loc' = [loc EXCEPT ![c][r] = [serverEnv EXCEPT !.work = merged]]
                  /\ cnt' = [cnt EXCEPT !.mid[c] = @ + 1]
       \/ \* kein Merge (nicht zusammenführbar oder Widerspruch)
          /\ IF pend # <<>> /\ L.ex
             THEN /\ loc' = [loc EXCEPT ![c][r] =
                        IF own /\ q2 = <<>> /\ OwnBatchAdoptsServer
                        THEN serverEnv
                        ELSE [L EXCEPT !.snap = b.val, !.sv = b.ver, !.tomb = FALSE,
                                       !.kd = IF own /\ q2 = <<>> THEN L.work # b.val ELSE @]]
                  /\ IF fConflict
                     THEN /\ ob' = [ob EXCEPT ![c][r] = WithoutOrigin(MarkConflict(q2, "stale"), b.origin)]
                          /\ cfl' = [cfl EXCEPT ![c] = flagged \cup
                                      {Conflict(r, pend[1].mid, "stale", TRUE, pend[1].base, b.ver, FALSE, "pull")}]
                     ELSE /\ ob' = [ob EXCEPT ![c][r] = q2]
                          /\ cfl' = [cfl EXCEPT ![c] = flagged]
             ELSE /\ loc' = [loc EXCEPT ![c][r] = serverEnv]
                  /\ ob' = [ob EXCEPT ![c][r] = q2]
                  /\ cfl' = [cfl EXCEPT ![c] = flagged]
          /\ UNCHANGED cnt

Pull(c) ==
    /\ cur[c] < Len(feed)
    /\ LET b == feed[cur[c] + 1]
           r == b.res
           q == ob[c][r]
           L == loc[c][r]
           own == b.origin # Srv /\ \E i \in DOMAIN q : q[i].mid = b.origin
           pend == SelectSeq(q, LAMBDA e : e.st # "clean")
       IN /\ cur' = [cur EXCEPT ![c] = @ + 1]
          /\ IF b.tomb THEN PullTomb(c, b, r, q, L, own, pend)
                       ELSE PullUpsert(c, b, r, q, L, own, pend)
    /\ UNCHANGED <<srvVars, hoVars, rbg, hlg, needsPull, frozen, sent, born, made, discarded>>

\* Nach vollständigem Pull darf das Schreibgerät wieder aufsetzen
FinishPull(c) ==
    /\ needsPull[c] /\ cur[c] = Len(feed)
    /\ needsPull' = [needsPull EXCEPT ![c] = FALSE]
    /\ UNCHANGED <<srvVars, hoVars, ob, loc, cur, cfl, rbg, hlg, frozen, sent, born, made, discarded, cnt>>

\* _healStaleConflicts: veraltete Basis, die nur der eigene Stand erklärt
HealStale(c) ==
    \E k \in cfl[c] :
        LET r == k.r
            L == loc[c][r]
            q == ob[c][r]
            idx == {i \in DOMAIN q : q[i].mid = k.mid}
        IN /\ k.code = "stale" /\ ~k.foreign /\ k.base = k.known
           /\ r \in Full /\ L.ex /\ ~L.tomb
           /\ idx # {}
           /\ LET e == q[CHOOSE i \in idx : TRUE]
              IN /\ Len(q) > 1 \/ L.work # e.body
                 /\ <<r, "stale">> \notin hlg[c]
                 /\ Requeue(c, r, L.sv, {}, 0)
                 /\ hlg' = [hlg EXCEPT ![c] = @ \cup {<<r, "stale">>}]
                 /\ cfl' = [cfl EXCEPT ![c] = DropConflicts(c, r)]
           /\ UNCHANGED <<srvVars, hoVars, cur, rbg, needsPull, frozen, sent, born, made>>

-----------------------------------------------------------------------------
(* Nutzer löst Konflikte (LocalConflictRecovery)                           *)

CanResolve == cnt.res < MaxResolutions

\* acceptConflictServerState
AcceptServer(c, r) ==
    /\ CanResolve /\ HasConflict(c, r)
    /\ LET L == loc[c][r]
           q == ob[c][r]
           dropLocal == L.tomb \/ (Permanent(c, r) /\ L.sv = 0)
       IN /\ L.tomb \/ L.sv # 0 \/ Permanent(c, r)
          /\ loc' = [loc EXCEPT ![c][r] = IF dropLocal THEN [EmptyLoc EXCEPT !.tomb = L.tomb]
                                          ELSE [L EXCEPT !.work = L.snap, !.del = FALSE, !.kd = FALSE]]
          /\ ob' = [ob EXCEPT ![c][r] = <<>>]
          /\ discarded' = discarded \cup ((L.work \cup Bodies(q)) \ (IF dropLocal THEN {} ELSE L.snap))
          /\ cfl' = [cfl EXCEPT ![c] = DropConflicts(c, r)]
          /\ cnt' = [cnt EXCEPT !.res = @ + 1]
    /\ UNCHANGED <<srvVars, hoVars, cur, rbg, hlg, needsPull, frozen, sent, born, made>>

\* forceLocalState: lokalen Stand auf der gezogenen Version erzwingen
ForceLocal(c, r) ==
    /\ CanResolve /\ HasConflict(c, r)
    /\ r \in Full /\ ~Permanent(c, r)
    /\ loc[c][r].ex /\ ~loc[c][r].tomb
    /\ Requeue(c, r, loc[c][r].sv, loc[c][r].snap \ loc[c][r].work, 1)
    /\ cfl' = [cfl EXCEPT ![c] = DropConflicts(c, r)]
    /\ UNCHANGED <<srvVars, hoVars, cur, rbg, hlg, needsPull, frozen, sent, born, made>>
\* retryConflictOnCurrentServerVersion ("Erneut senden")
Retry(c, r) ==
    /\ CanResolve
    /\ \E k \in cfl[c] : k.r = r /\ k.code # "ref"
    /\ ~Permanent(c, r)
    /\ LET L == loc[c][r]
           q == ob[c][r]
           old == q[1]
           nm == NextMid(c)
       IN /\ ~L.tomb /\ L.sv # 0 /\ q # <<>>
          /\ ob' = [ob EXCEPT ![c][r] =
                [i \in DOMAIN q |->
                    IF i = 1
                    THEN [old EXCEPT !.mid = nm, !.base = L.sv, !.st = "pending",
                                     !.claimed = FALSE, !.dep = NoMid, !.err = "none"]
                    ELSE [q[i] EXCEPT !.st = IF @ = "conflict" THEN "pending" ELSE @,
                                      !.err = IF q[i].st = "conflict" THEN "none" ELSE @,
                                      !.dep = IF @ = old.mid THEN nm ELSE @]]]
          /\ discarded' = discarded \cup (IF r \in Full THEN L.snap \ old.body ELSE {})
          /\ cfl' = [cfl EXCEPT ![c] = DropConflicts(c, r)]
          /\ cnt' = [cnt EXCEPT !.mid[c] = @ + 1, !.res = @ + 1]
    /\ UNCHANGED <<srvVars, hoVars, loc, cur, rbg, hlg, needsPull, frozen, sent, born, made>>

-----------------------------------------------------------------------------
(* Schreibgerät: Übernahme und Übergabe                                    *)

\* SyncClientRegistry.RegisterAsync mit takeOverWriting
Takeover(c) ==
    /\ cnt.to < MaxTakeovers
    /\ writer # c /\ ~hoReq /\ ho.st # "pending"
    /\ writer' = c
    /\ needsPull' = [needsPull EXCEPT ![c] = TRUE]
    /\ cnt' = [cnt EXCEPT !.to = @ + 1]
    /\ UNCHANGED <<srvVars, hoReq, ho, ob, loc, cur, cfl, rbg, hlg, frozen, sent, born, made, discarded>>

\* Quelle: alles gesendet und gezogen, Schreibsperre, BeginAsync
BeginHandover(c) ==
    /\ cnt.ho < MaxHandovers
    /\ ho.st = "none" /\ writer = c /\ ~frozen[c]
    /\ \A r \in Res : ob[c][r] = <<>>
    /\ cur[c] = Len(feed)
    /\ ho' = [st |-> "pending", src |-> c, frozen |-> Len(feed)]
    /\ frozen' = [frozen EXCEPT ![c] = TRUE]
    /\ cnt' = [cnt EXCEPT !.ho = @ + 1]
    /\ UNCHANGED <<srvVars, writer, hoReq, ob, loc, cur, cfl, rbg, hlg, needsPull, sent, born, made, discarded>>

\* CancelAsync oder Ablauf nach 15 Minuten
EndHandover ==
    /\ ho.st = "pending"
    /\ ho' = [ho EXCEPT !.st = "none"]
    /\ frozen' = [frozen EXCEPT ![ho.src] = FALSE]
    /\ UNCHANGED <<srvVars, writer, hoReq, ob, loc, cur, cfl, rbg, hlg, needsPull, sent, born, made, discarded, cnt>>

\* Ziel: registriert, bis zur eingefrorenen Revision gezogen, CompleteAsync
CompleteHandover(t) ==
    /\ ho.st = "pending" /\ t # ho.src /\ writer = ho.src
    /\ cur[t] = ho.frozen
    /\ writer' = t
    /\ hoReq' = TRUE
    /\ ho' = [ho EXCEPT !.st = "none"]
    /\ frozen' = [frozen EXCEPT ![ho.src] = FALSE]
    /\ UNCHANGED <<srvVars, ob, loc, cur, cfl, rbg, hlg, needsPull, sent, born, made, discarded, cnt>>

-----------------------------------------------------------------------------
(* Assistent: ConnectorWriter.WriteAsync (Batch ohne Ursprungsmutation)    *)

SrvWrite(r) ==
    /\ cnt.foreign < MaxForeign
    /\ FreezeDuringHandover => ho.st # "pending"
    /\ sSt[r] = "live"
    /\ LET t == <<Srv, cnt.foreign + 1>>
           v == sVer[r] + 1
       IN /\ sVer' = [sVer EXCEPT ![r] = v]
          /\ sVal' = [sVal EXCEPT ![r] = @ \cup {t}]
          /\ feed' = Append(feed, [res |-> r, ver |-> v, tomb |-> FALSE, origin |-> Srv,
                                   val |-> sVal[r] \cup {t}])
          /\ made' = made \cup {<<t, r>>}
    /\ wrote' = [wrote EXCEPT ![r] = @ \cup {Srv}]
    /\ cnt' = [cnt EXCEPT !.foreign = @ + 1]
    /\ UNCHANGED <<sSt, rcpt, bad, hoVars, devVars, sent, born, discarded>>

SrvDelete(r) ==
    /\ ForeignDeletes
    /\ cnt.foreign < MaxForeign
    /\ FreezeDuringHandover => ho.st # "pending"
    /\ sSt[r] = "live"
    /\ LET v == sVer[r] + 1 IN
       /\ sSt' = [sSt EXCEPT ![r] = "gone"]
       /\ sVer' = [sVer EXCEPT ![r] = v]
       /\ sVal' = [sVal EXCEPT ![r] = {}]
       /\ feed' = Append(feed, [res |-> r, ver |-> v, tomb |-> TRUE, origin |-> Srv, val |-> {}])
    /\ wrote' = [wrote EXCEPT ![r] = @ \cup {Srv}]
    /\ cnt' = [cnt EXCEPT !.foreign = @ + 1]
    /\ UNCHANGED <<rcpt, bad, hoVars, devVars, sent, born, made, discarded>>

-----------------------------------------------------------------------------
(* Ende eines Ablaufs: alles gezogen, nichts sendbereit beim Schreibgerät. *)
(* Ein Zustand ohne Folgeaktion außerhalb davon ist ein Deadlock.          *)

BlockedByParentConflict(c, r) ==
    /\ AwaitsRef(c, r)
    /\ ob[c][Parent(r)] # <<>>
    /\ ob[c][Parent(r)][1].st = "conflict"

Settled ==
    /\ \A c \in Clients : cur[c] = Len(feed)
    /\ ho.st = "none"
    /\ \A r \in Res :
          LET q == ob[writer][r] IN
          IF q = <<>> THEN TRUE
          ELSE q[1].st = "conflict" \/ BlockedByParentConflict(writer, r)

Done == Settled /\ UNCHANGED vars

-----------------------------------------------------------------------------

InitOrder == CHOOSE s \in [1..Cardinality(InitLive) -> InitLive] :
                \A i, j \in DOMAIN s : i # j => s[i] # s[j]

Init ==
    /\ sSt = [r \in Res |-> IF r \in InitLive THEN "live" ELSE "none"]
    /\ sVer = [r \in Res |-> IF r \in InitLive THEN 1 ELSE 0]
    /\ sVal = [r \in Res |-> {}]
    /\ feed = [i \in DOMAIN InitOrder |->
                  [res |-> InitOrder[i], ver |-> 1, tomb |-> FALSE, origin |-> Srv, val |-> {}]]
    /\ rcpt = {}
    /\ writer = FirstWriter
    /\ hoReq = FALSE
    /\ ho = [st |-> "none", src |-> FirstWriter, frozen |-> 0]
    /\ ob = [c \in Clients |-> [r \in Res |-> <<>>]]
    /\ loc = [c \in Clients |-> [r \in Res |->
                IF r \in InitLive THEN [EmptyLoc EXCEPT !.ex = TRUE, !.sv = 1] ELSE EmptyLoc]]
    /\ cur = [c \in Clients |-> Cardinality(InitLive)]
    /\ cfl = [c \in Clients |-> {}]
    /\ rbg = [c \in Clients |-> [r \in Res |-> 0]]
    /\ hlg = [c \in Clients |-> {}]
    /\ needsPull = [c \in Clients |-> FALSE]
    /\ frozen = [c \in Clients |-> FALSE]
    /\ sent = {}
    /\ born = InitLive
    /\ made = {}
    /\ discarded = {}
    /\ wrote = [r \in Res |-> {}]
    /\ bad = {}
    /\ cnt = [ed |-> [c \in Clients |-> 0], mid |-> [c \in Clients |-> 0],
              foreign |-> 0, lost |-> 0, late |-> 0, ho |-> 0, to |-> 0, res |-> 0]

Next ==
    \/ \E c \in Clients, r \in Res :
          \/ Create(c, r) \/ Update(c, r) \/ Delete(c, r)
          \/ Push(c, r)
          \/ AcceptServer(c, r) \/ ForceLocal(c, r) \/ Retry(c, r)
    \/ \E c \in Clients :
          \/ Pull(c) \/ FinishPull(c) \/ HealStale(c)
          \/ Takeover(c) \/ BeginHandover(c) \/ CompleteHandover(c)
    \/ EndHandover
    \/ Late
    \/ \E r \in Res : SrvWrite(r) \/ SrvDelete(r)
    \/ Done

Spec == Init /\ [][Next]_vars

-----------------------------------------------------------------------------
(* Eigenschaften                                                           *)

\* Eine angenommene Mutation ersetzt genau die Version, auf der sie aufbaut.
BaseMatchesReplaced == "base" \notin bad

\* Kein verlorenes Update: Was eine Änderung auf dem Server ersetzt, steht in
\* ihrem Body oder wurde vom Nutzer bewusst verworfen.
NoLostUpdate == "lost" \notin bad

\* Nur Mutationen des Schreibgeräts werden angenommen.
OnlyWriterAccepted == "writer" \notin bad

\* Jede Mutation wirkt höchstens einmal (ein Batch je Mutation-ID).
AppliedAtMostOnce ==
    \A i, j \in DOMAIN feed :
        (i < j /\ feed[i].origin # Srv) => feed[i].origin # feed[j].origin

\* Versionen einer Ressource steigen im Feed streng.
VersionsMonotonic ==
    \A i, j \in DOMAIN feed :
        (i < j /\ feed[i].res = feed[j].res) => feed[i].ver < feed[j].ver

\* Während einer Übergabe bleibt die eingefrorene Revision die letzte.
FeedFrozenDuringHandover == ho.st = "pending" => Len(feed) = ho.frozen

\* Eine fehlende Abhängigkeit ist nie ein Konflikt.
NoDependencyConflict ==
    \A c \in Clients : \A k \in cfl[c] :
        /\ k.code # "dep"
        /\ k.code = "ref" => ~k.pp

\* Konflikte nur, wenn ein anderer Akteur die Ressource geschrieben hat.
\* Ausgenommen: bekannter Befund "own_tombstone" (README, Befunde).
NoSpuriousConflict ==
    \A c \in Clients : \A k \in cfl[c] :
        (k.code # "ref" /\ k.cause # "own_tombstone") => \E a \in wrote[k.r] : a # c

\* Strenge Fassung ohne Ausnahme (Lauf mit erwarteter Verletzung).
NoSpuriousConflictStrict ==
    \A c \in Clients : \A k \in cfl[c] :
        k.code # "ref" => \E a \in wrote[k.r] : a # c

\* Keine Änderung geht still verloren: Jedes Token steht auf dem Server, wartet
\* noch beim Gerät, wurde bewusst verworfen oder die Ressource ist gelöscht.
NoSilentLoss ==
    \A p \in made :
        LET t == p[1]
            r == p[2]
        IN \/ t \in sVal[r]
           \/ Deleted(r)
           \/ t \in discarded
           \/ /\ t[1] \in Clients
              /\ \E i \in DOMAIN ob[t[1]][r] : ob[t[1]][r][i].st # "clean" /\ t \in ob[t[1]][r][i].body

\* Ein Gerät ohne wartende Einträge und Konflikte, das alles gezogen hat,
\* zeigt genau den Serverstand (Cursor überspringt nichts, Konvergenz).
Converged(c, r) ==
    IF sSt[r] = "live"
    THEN /\ loc[c][r].ex /\ ~loc[c][r].del
         /\ loc[c][r].sv = sVer[r]
         /\ loc[c][r].work = sVal[r]
    ELSE ~loc[c][r].ex

CaughtUpIdle(c, r) == cur[c] = Len(feed) /\ ob[c][r] = <<>> /\ ~HasConflict(c, r)

\* Ausgenommen: bekannter Befund "own_batch_keeps_work" (Marke kd).
ConvergedWhenCaughtUp ==
    \A c \in Clients : \A r \in Res :
        (CaughtUpIdle(c, r) /\ ~loc[c][r].kd) => Converged(c, r)

\* Strenge Fassung ohne Ausnahme (Lauf mit erwarteter Verletzung).
ConvergedWhenCaughtUpStrict ==
    \A c \in Clients : \A r \in Res : CaughtUpIdle(c, r) => Converged(c, r)

TypeOK ==
    /\ writer \in Clients
    /\ \A c \in Clients : cur[c] \in 0..Len(feed)
    /\ \A r \in Res : sSt[r] \in {"none", "live", "gone"}
=============================================================================
