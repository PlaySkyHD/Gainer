<details>
<summary><b>CI failed</b>: The issue-linkage verification job failed with exit code 1 because PR #658 lacks a manually linked issue, even though the PR text references #636. The analyzer attributes this to missing PR metadata rather than the runbook and OpenSpec documentation changes, so the failure is not change-related.</summary>

### Overview
The issue-linkage verification job failed with exit code 1 because PR #658 lacks a manually linked issue, even though the PR text references #636. The analyzer attributes this to missing PR metadata rather than the runbook and OpenSpec documentation changes, so the failure is not change-related.

### Failures

#### Verify issue linkage metadata failed: PR #658 has no manually linked issue
- **Type**: configuration
- **Affected jobs**: 145336112502
- **Related to change**: no
- **Confidence**: high
- **Root cause**: The check reports `issues: []` and exits with code 1 because the PR lacks the required manual issue linkage. The PR documentation references issue #636, but that reference does not satisfy the check’s repository linkage requirement. The supplied changes are runbook and OpenSpec documentation; they do not change the linkage check or its configuration, so this is a PR metadata omission rather than a failure caused by those edits.
- **Suggested fix**: Link PR #658 to issue #636 using the repository’s issue-linkage procedure, for example `issue_linkage.py link --repo PlaySkyHD/Gainer --pr 658 --issue 636`, then rerun the check.

### Summary
- **Change-related failures**: 0
- **Infrastructure/flaky failures**: 0
- **Recommended action**: Link PR #658 to issue #636 using the repository’s issue-linkage procedure, for example `issue_linkage.py link --repo PlaySkyHD/Gainer --pr 658 --issue 636`, then rerun the check.
</details>

<details>
<summary><b>Code Review</b> <kbd>✅ Approved</kbd> <kbd>🟢 Low risk</kbd> <kbd>1 closed / 1 findings</kbd></summary>

Das Runbook und die OpenSpec-Anforderungen dokumentieren TestFlight-Abläufe; ausführbarer Code, Workflows und operative Einstellungen bleiben unverändert.

Adds a German and English external TestFlight / Beta App Review runbook section to `deploy/RUNBOOK.md` plus the archived OpenSpec change `prepare-external-testflight-review`. The placeholder check now reports a failure instead of printing 0 when the privacy page fails to load, so no issues remain open.

<details>
<summary><kbd>✅ 1 closed</kbd></summary>

<details>
<summary>✅ <b>Edge Case:</b> Placeholder check prints 0 when the privacy page fails to load</summary>

> <kbd>📄 deploy/RUNBOOK.md:154-158</kbd> <kbd>📄 openspec/specs/operations/spec.md:410</kbd>
> The step `curl -s https://<GAINER_SITE>/datenschutz | grep -c 'nicht konfiguriert'` is supposed to confirm that the operator variables are set. It also prints `0` when the request fails: a wrong domain, a TLS or DNS error, or a 404/502 response all give `grep` an empty or unrelated body, and the step tells the operator to expect exactly `0`. The page could then go to Apple's Beta App Review with `[nicht konfiguriert]` still in it, even though the check looked fine. Have curl fail on HTTP errors and only run the count once the page has actually loaded, for example by also checking for a known string such as `Datenschutz`.

</details>

</details>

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

> [!TIP]
> Comment <code>Gitar fix CI</code> or enable auto-apply: <code>gitar auto-apply:on</code>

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
