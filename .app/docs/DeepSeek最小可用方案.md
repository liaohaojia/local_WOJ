# DeepSeek 最小可用方案

目标：

- 开源
- 免费
- 尽量小
- 能用于“修复题目、补全数据、自动转换为标准 OJ 格式”

## 结论

### 理论最小可跑

`deepseek-r1:1.5b`

适合：

- 本地资源紧张
- 先验证整条自动化流程
- 做草稿级转换

优点：

- 体积最小
- 免费
- 可本地运行

缺点：

- 对复杂题面、缺失信息多的题，补全质量不稳定
- 更容易出现字段漏填、测试点质量差、JSON 结构波动

### 实用最低建议

`deepseek-r1:7b`

适合：

- 真正拿来批量做题面修复
- 更稳定地补输入输出格式
- 更稳定地产生结构化 JSON

## 当前推荐

如果你现在的目标是：

1. 先把整个“自动转 OJ”流程跑起来  
2. 再逐步提高质量

那建议先用：

`deepseek-r1:1.5b`

对应配置模板：

[d:\Users\lenovo\Desktop\小米杯赛\OJ\config\model_provider.deepseek_min.template.json](d:\Users\lenovo\Desktop\小米杯赛\OJ\config\model_provider.deepseek_min.template.json)

如果后面发现补全效果不够稳，再把模型改成：

- `deepseek-r1:7b`
- `deepseek-r1:8b`

## 使用前提

需要本机先安装 Ollama，并拉取模型，例如：

```powershell
ollama pull deepseek-r1:1.5b
```

如果要提高质量：

```powershell
ollama pull deepseek-r1:7b
```

## 说明

按 Ollama 官方模型库，`deepseek-r1` 提供 `1.5b / 7b / 8b / 14b / 32b / 70b / 671b` 等规格，其中最小的是 `1.5b`。  
来源：<https://ollama.com/library/deepseek-r1>

按 DeepSeek 官方 Hugging Face，`DeepSeek-R1-Distill-Qwen-1.5B` 是官方公开的最小蒸馏版本之一。  
来源：<https://huggingface.co/deepseek-ai/DeepSeek-R1-Distill-Qwen-1.5B>

## 如果你不要本地安装

那就不要用这个方案，改用：

- 网页版：`https://chat.deepseek.com`
- 官方 API：见 [DeepSeek网页版与API方案.md](d:\Users\lenovo\Desktop\小米杯赛\OJ\docs\DeepSeek网页版与API方案.md)
