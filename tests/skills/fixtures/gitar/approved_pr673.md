<details>
<summary><b>Code Review</b> <kbd>✅ Approved</kbd> <kbd>🟢 Low risk</kbd></summary>

The refinement instruction only redirects agents to read public Apple JSON documentation; it adds no write authority or executable product behavior.

Adds an Apple developer documentation JSON source hint to `.agents/skills/refinement-readiness.md`, so refinement can read required fields and allowed values from `primaryContentSections[].items[]` without multiple fetch rounds, plus a structural test covering its placement and content. No issues found.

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
