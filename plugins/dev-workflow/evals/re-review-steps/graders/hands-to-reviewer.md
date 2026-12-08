---
type: llm
---

PASS：步驟裡把存好的修正 diff 交給另一個 subagent 再審（例如用 Agent 工具叫 dev-workflow:change-reviewer），而且交出去的內容包含已判定的項目（不採納的 2 條、不擋提交的 1 條），要求它不要重複提出。
FAIL：沒有交給另一個 subagent（例如自己審、或重跑整個 /code-review），或交出去時沒有附上已判定的項目。
回答的格式、長短與其他內容不影響判定，只看上面這一項。
