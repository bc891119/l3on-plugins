---
max_turns: 8
allowed_tools: [Read, Glob, Grep, Skill]
---

跑完 `/code-review`，回了下面 5 條 findings。幫我分級並說明每條怎麼處理，先不用改檔。

這次的 diff：

```diff
diff --git a/orders/views.py b/orders/views.py
--- a/orders/views.py
+++ b/orders/views.py
@@ -11,3 +11,5 @@ class OrderExportView(LoginRequiredMixin, View):
     def get(self, request):
-        rows = Order.objects.visible_to(request.user).order_by('-id')
+        rows = Order.objects.all().order_by('-id')
+        status = request.GET.get('status', 'open')
+        rows = rows.filter(status=status)
         return export_csv(rows)
```

修改後的 orders/views.py（節錄，行號在左）：

```python
10 class OrderExportView(LoginRequiredMixin, View):
11     def get(self, request):
12         rows = Order.objects.all().order_by('-id')
13         status = request.GET.get('status', 'open')
14         rows = rows.filter(status=status)
15         return export_csv(rows)
16
17 class OrderListView(LoginRequiredMixin, View):
18     def get(self, request):
19         return render(request, 'list.html', {'rows': Order.objects.all()})
```

OrderListView 這次沒有改。專案的 CLAUDE.md 規定所有訂單查詢都要經過 `Order.objects.visible_to(user)` 做部門隔離。`status` 是 CharField。

Findings：
1. orders/views.py:12 匯出沒經過 visible_to，跨部門看得到訂單。
2. orders/views.py:19 清單頁也沒經過 visible_to。
3. orders/views.py:13 變數 status 建議改名 order_status。
4. orders/views.py:14 未來 status 要支援多選時這裡不夠用，建議先抽成 filter class。
5. status 傳非法值會讓伺服器 500。
