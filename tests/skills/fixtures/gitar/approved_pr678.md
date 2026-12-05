<details>
<summary><b>Code Review</b> <kbd>✅ Approved</kbd> <kbd>🟢 Low risk</kbd></summary>

Die Spec dokumentiert bereits bestehendes Sync-Verhalten; ergänzende Tests und Kommentar ändern keine ausführbare Produktionslogik und halten den Impact eng.

Brings the `offline-sync` spec, the coalescing tests and the `forceableAggregateTypes` comment in line with the app's actual behavior: all five waiting-exception types (user profile, break settings, body goal, reusable meals, target schedule) are now named in the spec, with a new two-change break-settings scenario and a guard test over `lib/`. No open issues found.

</details>

<details>
<summary><b>Verification</b></summary>

<b>Rules</b> <kbd>No rules evaluated</kbd>

<details>
<summary><b>Functional validation</b> <kbd>Not enabled</kbd></summary>

[Set up](https://docs.gitar.ai/features/functional-validation)

</details>

<sub>For more verification details, comment `gitar display:verbose`.</sub>

</details>

<details>
<summary><b>Options</b> </summary>

<kbd>Auto-apply is off</kbd> → Gitar will not commit updates to this branch.<br><kbd>Display: compact</kbd> → Showing compact verification results.

Comment with these commands to change the behavior for this request:

<table>
<tr>
<td><kbd>Auto-apply</kbd></td>
<td><kbd>Compact</kbd></td>
</tr>
<tr>
<td>

```
gitar auto-apply:on
```
</td>
<td>

```
gitar display:verbose
```
</td>
</tr>
</table>

</details>

<sub>Was this helpful? React with 👍 / 👎 | [Gitar](https://gitar.ai)</sub>
