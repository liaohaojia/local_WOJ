# 工作交接文档：OJ 项目

## 1. 当前交付形态

当前这套 OJ 已整理为桌面本地运行版本，工作区固定为：

- `D:\Apps\oj`

工作区根目录已精简，主体内容全部收进：

- `D:\Apps\oj\.app`

当前默认访问方式：

- 首选：`http://oj.local/`
- 备用：`http://localhost/`

服务当前默认监听端口：

- `80`

正常使用时不再需要手动双击启动脚本；浏览器直接打开上面的地址即可。

## 2. 当前目录结构

### 工作区根目录

- 主体目录：`D:\Apps\oj\.app`

### `.app` 内部目录

- 前端：`D:\Apps\oj\.app\frontend`
- 服务端：`D:\Apps\oj\.app\server`
- 脚本：`D:\Apps\oj\.app\scripts`
- 配置：`D:\Apps\oj\.app\config`
- Prompt：`D:\Apps\oj\.app\prompts`
- 文档：`D:\Apps\oj\.app\docs`
- 题库数据：`D:\Apps\oj\.app\data`

## 3. 关键入口文件

### 前端

- 页面：`D:\Apps\oj\.app\frontend\index.html`
- 脚本：`D:\Apps\oj\.app\frontend\app.js`
- 样式：`D:\Apps\oj\.app\frontend\styles.css`

### 服务端

- 主服务：`D:\Apps\oj\.app\server\oj_local_server.ps1`
- 真实判题：`D:\Apps\oj\.app\server\real_judge.ps1`

### 启停脚本

- 启动：`D:\Apps\oj\.app\scripts\start_oj.ps1`
- 停止：`D:\Apps\oj\.app\scripts\stop_oj.ps1`
- 自检：`D:\Apps\oj\.app\scripts\self_check.ps1`

说明：

- 顶层 `start_oj.bat` 已删除
- 当前仍保留内部 `start_oj.ps1`，因为本地自启和服务启动逻辑仍依赖它

### 题面/题库转换

- 标准题面 -> 标准题库包：`D:\Apps\oj\.app\scripts\convert_markdown_folder_to_package.ps1`
- 原始题面 -> OJ 草稿包：`D:\Apps\oj\.app\scripts\build_oj_draft_from_raw.ps1`
- 原始题面 -> LLM 任务：`D:\Apps\oj\.app\scripts\build_llm_tasks_from_raw.ps1`
- LLM JSON -> 标准题库包：`D:\Apps\oj\.app\scripts\build_package_from_llm_json.ps1`
- Mock/真实流程串联：`D:\Apps\oj\.app\scripts\run_raw_to_llm_package.ps1`
- 真实 provider 自检：`D:\Apps\oj\.app\scripts\test_model_provider.ps1`
- DeepSeek Chat 一键流程：`D:\Apps\oj\.app\scripts\run_deepseek_chat_pipeline.ps1`
- DeepSeek Reasoner 一键流程：`D:\Apps\oj\.app\scripts\run_deepseek_reasoner_pipeline.ps1`

## 4. 当前已实现状态

### 已完成

- 工作区根目录已精简，仅保留隐藏主体 `.app`
- OJ 可通过 `http://oj.local/` 和 `http://localhost/` 访问
- 题目列表与题目详情接口可用
- 题库管理已统一“总题库 / 当前小题库”命名
- `C / C++ / JAVA / PYTHON` 真实判题可用
- 结果面板可展示：
  - 最后一次提交时间
  - 通过测试点
  - 平均占用内存
  - 平均 CPU 时间
  - 平均墙钟时间
- 切题时清空旧结果，结果防串
- 提交时显示“正在提交...”动画
- 自动保存
- 提交历史
- 上一题 / 下一题按钮逻辑接入
- 导入标准题库包
- 每题展示两个样例
- 样例带说明
- 复制按钮只复制输入
- 题目页支持：
  - 标签
  - 数据范围与约定
  - 代码限制
- 标准 OJ 题面打包
- 原始题面转 OJ 草稿包
- DeepSeek API 接入骨架
- DeepSeek provider 自检可跑通

### 部分完成

- VS 风格补全
  - 已有基础词库
  - 支持方向键、Tab/Enter
  - 但不是完整 IntelliSense

- VS 风格高亮 / 括号匹配
  - 已有基础高亮层
  - 已有基础括号匹配
  - 但视觉效果和完整度还不够像 VS2017

- 限制检测
  - 已做增强版静态检测
  - 包括语言限制、STL 限制、直接递归限制
  - 链表题容器替代检测
  - 有序结构题明显二重循环复杂度风险检测
  - 还不是 AST/编译器级的严格检测

### 未完成

- 更严格的复杂度/算法限制自动检测
- 更接近 VS2017 的完整提示词与编辑体验
- 大题库管理的进一步交互能力

## 5. 当前已知问题 / 风险点

### 5.1 前端体验仍需打磨

- 补全和高亮已经接入，但还没有做到完整 IDE 体验
- 后续可继续优化：
  - 更精细的 token 分类
  - 补全列表排序
  - 更好的补全触发条件
  - 更自然的括号匹配高亮

### 5.2 多语言真实判题依赖本机环境

- 当前机器已验证 `C / C++ / JAVA / PYTHON` 可用
- 若迁移机器，需要重新确认编译器和运行时环境

### 5.3 限制检测仍是基础版

- 目前不是精确编译级限制检测
- 复杂题目的“算法限制”仍无法严格判定
- 当前能拦住一部分明显违规写法，但仍不是完整语义分析

### 5.4 `oj.local` 依赖本机环境配置

- 当前已配置本机 `hosts`
- 当前已将 `oj.local` 纳入代理绕过
- 如果后续出现 `oj.local` 无法打开，优先检查：
  - Chrome 是否重启过
  - 本机代理设置是否改动
  - 必要时直接用 `http://localhost/`

## 6. 当前使用方式

### 打开

- 首选：在 Chrome 打开 `http://oj.local/`
- 备用：打开 `http://localhost/`

### 启动

- 正常情况下直接访问地址即可
- 如需手动拉起服务，可执行：
  - `D:\Apps\oj\.app\scripts\start_oj.ps1`

### 停止

- 如需手动停止服务，可执行：
  - `D:\Apps\oj\.app\scripts\stop_oj.ps1`

## 7. DeepSeek API 状态

### 已做

- 默认 provider 已改为 DeepSeek 官方 API 路线
- 已有配置模板：
  - `D:\Apps\oj\.app\config\model_provider.template.json`
  - `D:\Apps\oj\.app\config\model_provider.deepseek_reasoner.ready.json`
- 已有增强 prompt：
  - `D:\Apps\oj\.app\prompts\deepseek_oj_system_prompt.txt`
- provider 自检脚本已跑通

### 注意

- 当前配置通过环境变量 `DEEPSEEK_API_KEY` 取 key
- 不要把 key 直接写入仓库文件

## 8. 推荐下一步接手顺序

建议下一个对话按这个顺序继续：

1. 只做短回归验证，不跑长串联命令
2. 优先补完前端交互体验：
   - 补全
   - 高亮
   - 控制台交互
3. 继续做更精细的限制检测或题目级规则
4. 最后补前端编辑体验

## 9. 不要再犯的坑

### 9.1 不要跑超长整包回归命令

- 一条命令里不要串启动、接口、判题、等待、停止太多步骤
- 建议每次只短测一个接口，或先函数级验证，再做 HTTP 验证

### 9.2 小心 PowerShell 编码

- 新增 `.ps1/.md/.json` 文件后，最好重新用 `UTF8` 写一遍
- 否则 Windows PowerShell 5.1 容易出现中文乱码导致脚本解析错误

### 9.3 避免直接序列化复杂题目对象

- `/api/problems/1` 和 `/api/judge` 曾因直接 `ConvertTo-Json` 内部对象而卡住
- 当前已经改成：
  - `Convert-ToResponseProblem`
  - `Convert-ToJudgeProblem`
- 后续如果继续改字段，尽量走这两个投影函数

## 10. 待完善清单

### 10.1 题库体系

- 文件夹支持重命名
- 题目支持重命名
- 支持多选题目后批量复制 / 移动 / 删除
- 支持拖拽移动题目到其他文件夹
- 支持文件夹内搜索 / 标签筛选 / 排序
- 支持“全部展开 / 全部折叠”
- 支持误删恢复，至少补一个“撤销上一步”或回收站机制

### 10.2 导入链路

- 图片 OCR 链路补完：
  - 识别进度
  - 识别失败提示
  - 识别结果预览与人工修正
- 文本文件导入补完格式说明与异常提示：
  - `txt / md / docx / 图片`
  - 不支持格式时明确报错
  - 编码异常时明确提示
- AI 标准化补完步骤化状态：
  - 正在 OCR
  - 正在 AI 补全
  - 正在入库
  - 哪一步失败
- 增加题目去重，避免重复导入同一题
- 对“导入到已有文件夹 / 自动加入当前小题库 / 同时保留总题库”的组合场景做完整回归

### 10.3 编辑器体验

- 补全触发条件继续细化，减少无意义弹出
- 高亮继续细化 token 分类
- 增加当前行号高亮
- 增加注释快捷键
- 增加代码格式化入口
- 补做 `Tab / Enter / 缩进 / 补全` 交互专项回归

### 10.4 判题与限制检测

- 限制检测继续往题目级规则细化
- 条件允许时升级到 AST/语义级分析
- 失败测试点补输入 / 期望 / 实际对比
- 明确题目复制 / 移动 / 删除后，草稿代码和提交历史的归属策略

### 10.5 工程稳定性

- 为大题库管理功能补系统回归测试
- 增加 `library_store.json` 数据结构说明
- 增加老 `imported_package.json` 到新大题库模型的迁移说明
- 对启停脚本补“残留进程 / 残留端口”专项验证
