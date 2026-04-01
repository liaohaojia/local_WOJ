# 本地 OJ 前端说明

## 已完成内容

- 仿照你截图的样式实现了本地 OJ 前端
- 支持题目列表下拉切换
- 支持题面展示、样例展示、复制样例
- 支持代码编辑区、行号、字体大小、浅色/深色主题
- 支持补全排序、`Ctrl+Space` 手动触发补全、括号/引号自动配对、回车自动缩进、Tab/Shift+Tab 缩进
- 支持当前行高亮、块注释高亮、预处理指令高亮
- 支持提交后展示结果面板、测试点表格、下载源码
- 支持移动端三标签切换：题面 / 代码 / 结果
- 已接入 `第二章23道算法题_OJ版.md` 中的 23 道题

## 主要文件

- 前端页面：`D:\Apps\oj\.app\frontend\index.html`
- 前端逻辑：`D:\Apps\oj\.app\frontend\app.js`
- 前端样式：`D:\Apps\oj\.app\frontend\styles.css`
- 本地服务：`D:\Apps\oj\.app\server\oj_local_server.ps1`
- 启动脚本：`D:\Apps\oj\.app\scripts\start_oj.ps1`
- 停止脚本：`D:\Apps\oj\.app\scripts\stop_oj.ps1`

## 启动方式

正常情况下直接在 Chrome 打开：

- `http://oj.local/`

备用地址：

- `http://localhost/`

如需命令行手动启动：

```powershell
powershell -ExecutionPolicy Bypass -File .\.app\scripts\start_oj.ps1
```

停止服务：

```powershell
powershell -ExecutionPolicy Bypass -File .\.app\scripts\stop_oj.ps1
```

## 当前说明

当前前端已经接入本地真实评测链路：

- 题目数据和页面交互是真实可用的
- 提交结果面板是真实联通的
- `C / C++ / JAVA / PYTHON` 已接入真实编译或运行与测试点判题

当前仍待继续完善的部分：

- 更接近 VS2017 的补全、高亮与括号匹配体验
- 更严格的限制检测

