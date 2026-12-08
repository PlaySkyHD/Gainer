> [!NOTE]
> This author is opening PRs at a high volume, so reviews run on a faster model until the pace drops, or by **January 1** at the latest.

<details>
<summary><b>Code Review</b> <kbd>✅ Approved</kbd> <kbd>🟡 Medium risk</kbd></summary>

Missing-run gating and close/reopen instructions could interrupt active PR review or CI when workflow creation is delayed.

Adds a check that `pr_wait.py` expects `pull_request` runs for `ci.yml`, `openspec.yml`, `skills.yml` and `issue-linkage.yml` on PR heads targeting `main`, so missing runs keep the PR pending with a repair hint instead of reporting ready. No issues found.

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
> Your trial ends in 7 days — [upgrade now](https://app.gitar.ai/upgrade?utm_source=github&utm_medium=in_app&utm_campaign=in_app_upgrade&utm_content=footer) to keep code review, CI analysis, auto-apply, custom automations, and more.

<sub>Was this helpful? React with 👍 / 👎 | [Gitar](https://gitar.ai)</sub>
