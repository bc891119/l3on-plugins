# l3on-plugins 寫法慣例

給在這個 repo 寫 skill、reference、README 的 Claude 看，不隨外掛發布。判斷「一致」只對照本檔，沒列的寫法不算違反。

要加一條，先提議，使用者核准後才寫入；只收已經糾正過兩次的事（[best practices](https://code.claude.com/docs/en/best-practices)〈Keep CLAUDE.md short〉）。要寫進 `scripts/check.sh`，還要在 CHANGELOG 或 `git log` 出現過兩次以上，而且用單行比對就判斷得了；其餘標「人工」。

## 同一件事只寫一處

- 規則完整寫在有一手來源的那一處，其他地方用一句引用（`檔名〈章節〉`），不重述、不列不完整的清單。
- SKILL.md 寫流程與何時讀哪個 reference；reference 寫規則與檢查清單；README 寫給人看的安裝、需求與對外連線；CHANGELOG 記每版改了什麼。
- `templates/` 會複製到別的專案，讀的人看不到 skill，可以重述規則。

## 用詞

「檢查」欄寫 check.sh 的列，第一欄的詞不得出現在 `plugins/` 的 Markdown（evals 與反引號內不查）。

| 不寫 | 改寫 | 檢查 |
|---|---|---|
| `主要行動`、`主要操作` | 主要動作（元件名稱寫「主要按鈕」，兩者不混在同一句） | check.sh |
| `客戶` | 使用者（指和 Claude 對話的人）；作品的擁有者寫「機關或客戶」 | 人工 |
| `人工檢查點` 指檢查動作 | 「人工檢查點①～⑤」只指流程關卡，檢查動作寫「人工無障礙檢查」 | 人工 |

## 寫法

| 項目 | 寫法 | 檢查 |
|---|---|---|
| 沒有一手來源的數字 | 標「慣例」或「來自試作回饋」，標註只寫在第一次出現的地方 | 人工 |
| 腳本指令 | SKILL.md 寫完整的 `python3 ${CLAUDE_SKILL_DIR}/scripts/…`，對得上 `allowed-tools`；reference 不寫縮寫指令，改指向 SKILL.md〈腳本〉 | check.sh |
| 結束碼 | `0 …、1 …、2 …`，數字後空一格，不加「＝」 | 人工 |
| 版本 | `plugin.json` 的 version 要有對應的 CHANGELOG 標題 `## <外掛> <版本> - <日期>`；發版照 `dev-workflow:commit-message`〈一個 commit 一件事〉 | check.sh |
| eval prompt | 不以 `/` 開頭（開頭的 `/` 會直接執行指令） | check.sh |
