# 原始题面转 OJ 草稿说明

这个流程面向“还没有被整理成标准 OJ 格式”的原始题面。

## 当前能力

当前脚本可以把一个文件夹中的原始 `.md / .txt` 题面批量转换成 **OJ 草稿包**：

- 自动生成题号、题目名、题面草稿
- 尝试识别输入格式、输出格式、说明、样例
- 若识别到样例，会自动生成一个基础测试点
- 若没有识别到样例，会保留草稿提醒，等待人工补全

## 命令

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\build_oj_draft_from_raw.ps1 -SourceDir <原始题面目录> -OutputDir <输出目录> -PackageName <题库名> -CleanOutput
```

示例：

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\build_oj_draft_from_raw.ps1 `
  -SourceDir D:\Users\lenovo\Desktop\原始题面 `
  -OutputDir D:\Users\lenovo\Desktop\原始题面草稿包 `
  -PackageName 原始题面草稿包 `
  -CleanOutput
```

## 输出结果

输出目录会生成标准导入结构：

```text
输出目录/
├─ manifest.json
├─ problem_01/
│  ├─ problem.json
│  ├─ manifest.json
│  ├─ case01.in        可选
│  └─ case01.out       可选
└─ ...
```

其中：

- `problem.json` 会保留 `draftWarnings`
- `rawBody` 会保留原始题面文本
- 如果没有识别出样例，则不会自动生成正式测试点

## 适用场景

### 适合

- 原始题面已经是比较规范的文本
- 至少能分辨题目描述、输入输出或样例
- 想先快速得到一个可导入的“草稿包”

### 不适合

- PDF 图片扫描件
- 章节题混在一起、格式非常乱的文本
- 完全没有输入输出说明、也没有样例的题

## 下一步

这一步只是“原始题面 -> OJ 草稿包”。

后续要达到你的终极目标，还需要再接两层：

1. 接大语言模型，把原始题面自动改写成标准 OJ 题面
2. 让模型补全测试数据、参考答案和标准包

