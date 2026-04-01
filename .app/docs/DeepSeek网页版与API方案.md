# DeepSeek 网页版与 API 方案

如果你的要求是：

- 不装到本地
- 直接用网页版/官方在线服务
- 同时又要支持自动化“修复题目、补全数据、转成标准 OJ 格式”

那最合适的方案是：

## 结论

### 手动使用

用官方网页版：

- <https://chat.deepseek.com>

适合：

- 手工把题面贴进去
- 让模型帮你改写、补格式
- 再人工整理

### 自动化使用

用官方 API：

- 文档：<https://api-docs.deepseek.com/>
- 平台：<https://platform.deepseek.com>

适合：

- 批量处理题面
- 自动生成 JSON
- 自动转成 OJ 题库包
- 接入你当前这套本地 OJ 工具链

## 为什么不是“网页版直连”

网页版适合人工交互，但不适合脚本自动跑批。

要实现：

- 自动修复题目
- 自动补全输入输出
- 自动补全答案/测试点
- 自动生成标准题库包

更稳的做法是走官方 API，而不是模拟浏览器网页操作。

## 当前默认模板

我已经把默认 provider 模板改成了 DeepSeek 官方 API：

- [model_provider.template.json](d:\Users\lenovo\Desktop\小米杯赛\OJ\config\model_provider.template.json)

默认模型：

- `deepseek-chat`

另外还补了一个更偏推理的模板：

- [model_provider.deepseek_reasoner.template.json](d:\Users\lenovo\Desktop\小米杯赛\OJ\config\model_provider.deepseek_reasoner.template.json)

模型：

- `deepseek-reasoner`

## 你现在该怎么用

### 如果只想人工试

直接打开：

- <https://chat.deepseek.com>

### 如果想自动跑

1. 去 DeepSeek 平台申请 API Key  
2. 设置环境变量：

```powershell
$env:DEEPSEEK_API_KEY = "你的key"
```

3. 跑 provider 自检：

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\test_model_provider.ps1 -ConfigPath .\config\model_provider.template.json -StrictJson
```

4. 跑真实模型流程：

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\run_real_llm_pipeline.ps1 -SourceDir <原始题面目录> -WorkspaceDir <工作目录> -PackageName <题库名> -ConfigPath .\config\model_provider.template.json -CleanWorkspace
```

## 官方依据

DeepSeek 官网显示 Web、App、API 都可用。  
来源：<https://www.deepseek.com/en/>

DeepSeek API 文档说明其 API 兼容 OpenAI 风格，`base_url` 为 `https://api.deepseek.com`，示例接口为 `https://api.deepseek.com/chat/completions`。  
来源：<https://api-docs.deepseek.com/>
