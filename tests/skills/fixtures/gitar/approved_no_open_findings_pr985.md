<details>
<summary><b>Code Review</b> <kbd>✅ Approved</kbd> <kbd>🟢 Low risk</kbd></summary>

The analyzer exclusion and test-directory rename are narrowly scoped tooling changes, while the privacy test content and production behavior remain unchanged.

Updates the mobile analyzer exclusions and renames `test/ios` to `test/ios_privacy` so the privacy test remains analyzed. Approved; no open findings.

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
> Your trial ends in 2 days — [upgrade now](https://app.gitar.ai/upgrade?utm_source=github&utm_medium=in_app&utm_campaign=in_app_upgrade&utm_content=footer) to keep code review, CI analysis, auto-apply, custom automations, and more.

<sub>Was this helpful? React with 👍 / 👎 | [Gitar](https://gitar.ai)</sub>

<!-- gitar-dashboard-repost:01a2701f-3482-74af-9608-fff38ef25142:7675495020 -->
