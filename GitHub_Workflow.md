# 2. GitHub_Workflow.md
# AI Agent 项目 GitHub 维护全流程

本指南记录了 `demo1` 项目（远程仓库 `agent_demo1`）的版本控制及日常提交规范。

**项目基本信息：**
* **本地路径**：`/Users/sml259/Documents/New project/demo1/`
* **GitHub 用户名**：`cjw756ss`
* **远程仓库地址**：`https://github.com/cjw756ss/agent_demo1.git`

## 一、 首次初始化与推送到云端 (已完成记录)

### 1. 创建 `.gitignore`
在 `demo1` 根目录新建 `.gitignore`，这是屏蔽垃圾文件、保护代码纯净的核心：
```text
# Python 忽略文件
__pycache__/
*.py[cod]
.venv/
.env
backend/.env

# Flutter/Dart 忽略文件
.dart_tool/
.packages
.pub-cache/
.pub/
build/
ios/.generated/
android/.gradle/

# 系统文件
.DS_Store
```

### 2. 初始化与首次推送
```zsh
# 初始化本地 Git 仓库
git init

# 将所有文件加入暂存区
git add .

# 提交第一次记录
git commit -m "🎉 Initial commit: 搭建好前后端框架"

# 锁定分支名为 main
git branch -M main

# 绑定 GitHub 远程仓库
git remote add origin https://github.com/cjw756ss/agent_demo1.git

# 推送到 GitHub
git push -u origin main
```

## 二、 工程师日常开发流 (Daily Workflow)

以后每天写完代码，或者完成了一个小功能，只需在终端（确保在项目根目录 `demo1` 下）执行这“提交三板斧”：

### Step 1: 保存所有改动
```zsh
git add .
```

### Step 2: 写明修改内容（写日志）
```zsh
git commit -m "你的更新说明"
```
*(良好的命名习惯示例：`"feat: 增加前端聊天界面"` 或 `"fix: 修复后端跨域报错"`)*

### Step 3: 同步到云端
```zsh
git push
```
