<details>
<summary><b>Code Review</b> <kbd>✅ Approved</kbd> <kbd>🟡 Medium risk</kbd></summary>

The refinement guidance changes how counter updates are specified, which may leave parallel issues with inconsistent merge-time version references.

Ergänzt die Refinement-Regeln, damit fortlaufende Zähler wie `nativeSyncProtocolVersion` erst beim Merge anhand des aktuellen Stands auf `origin/main` festgelegt werden. Genehmigt; es wurden keine offenen Befunde gefunden.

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

---
> [!IMPORTANT]
> Your trial ends in 5 days — [upgrade now](https://app.gitar.ai/upgrade?utm_source=github&utm_medium=in_app&utm_campaign=in_app_upgrade&utm_content=footer) to keep code review, CI analysis, auto-apply, custom automations, and more.

<sub>Was this helpful? React with 👍 / 👎 | [Gitar](https://gitar.ai)</sub>
