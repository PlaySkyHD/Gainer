<details>
<summary><b>Code Review</b> <kbd>✅ Approved</kbd> <kbd>🟡 Medium risk</kbd></summary>

The new S3776 checker joins mobile FlutterChecks and CI, so complexity violations or tool setup errors could block mobile validation.

Adds a local Dart cognitive-complexity check (Sonar S3776) for the mobile app via a pinned `tools/dart-complexity` package and `scripts/check_dart_cognitive_complexity.py`, so threshold violations surface before the Sonar gate. No issues found.

</details>

<details>
<summary><b>Verification</b> <kbd>Dependencies 0/51 checked</kbd></summary>

<b>Rules</b> <kbd>No rules evaluated</kbd>

<details>
<summary><b>Dependencies</b> <kbd>0/51 checked</kbd></summary>

<dl>
<dd>

⬜ `_fe_analyzer_shared@103.0.0` <kbd>Not checked</kbd>
⬜ `analytica@0.1.5` <kbd>Not checked</kbd>
⬜ `analyzer@13.3.0` <kbd>Not checked</kbd>
⬜ `args@2.7.0` <kbd>Not checked</kbd>
⬜ `async@2.13.1` <kbd>Not checked</kbd>

</dd>
</dl>


46 more dependencies


</details>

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
