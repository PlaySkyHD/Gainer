> [!NOTE]
> This author is close to the monthly PR review limit, which resets on **January 1**. [Contact sales](mailto:support@gitar.ai) for a higher limit.

<details>
<summary><b>Code Review</b> <kbd>✅ Approved</kbd> <kbd>🟡 Medium risk</kbd></summary>

The updated agent rules restrict required checks and bot-control actions, but misreading their scope could disrupt normal PR workflows.

Der `code-review`-Skill stellt Gitar dauerhaft als optionalen Bot dar und hält die Verbote für Required-Checks, Auto-Apply, Auto-Approve und Steuerbefehle dauerhaft fest. Keine offenen Befunde; die Änderung ist genehmigt.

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

<sub>Was this helpful? React with 👍 / 👎 | Powered by [Gitar](https://gitar.ai) — free for open source</sub>
