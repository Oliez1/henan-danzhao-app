# 河南单招刷题 App（Flutter / Android）

离线刷题 + 艾宾浩斯复习 + 试卷 + AI 讲解/判分。当前版本：1.1.0。

新版界面采用蓝青渐变首页、圆角卡片、彩色功能图标、复习时间线和个人学习卡片；启动图标为“单”字书本 + 橙色对勾。

## 数据

- 题库：399 题（原题 379 + 补充题 20）。
- 试卷：11 套（语文 3、数学 3、职测 5），全部补全题号。
- 配图：7 张，随 App 打包。
- 数据文件：`assets/data/questions.json`、`papers.json`、`subjects.json`；配图在 `assets/images/`。
- 首次启动会把 JSON 导入本机 SQLite；错题、收藏、复习进度、试卷进度都存在本机。

## 功能

- 刷题：随机、只练错题、只练收藏、只练没做过、到期优先。
- 艾宾浩斯：答对按 1/3/7/15/30 天递进；答错回到第 1 天；记录上次/下次复习和连续答对次数。
- 试卷：整套、答题卡、中途保存、交卷提示、分数/正确率/错题列表。
- 选择：按科目/试卷/题型筛选。
- 我：错题本、收藏、试卷记录、统计。
- 设置：夜间模式、选项乱序；AI 服务商/Base URL/模型选择式配置，只需填 API Key（自定义网关时可手填 Base URL/模型）。
- AI：讲解流式显示；主观题（简答/解答/作文）AI 判分；未配置时可自评；DeepSeek 模型可选 `deepseek-flash` / `deepseek-v4-pro`。

## 判分

- 单选：字母匹配。
- 多选：集合完全匹配，漏选/多选都算错。
- 填空：去空格、转小写、全角转半角后匹配 `accepted_answers`。
- 简答/解答/作文：`grading_mode=ai`，用 AI 判分；未配置 AI 时刷题页可自评，试卷页按未判分处理。

## 构建环境

- Flutter 3.50.4 / Dart 3.14.4
- JDK 17
- Android SDK：platform 35/36、build-tools 35/36
- NDK：28.2.13676358
- CMake：3.22.1

## 构建

```powershell
flutter pub get
flutter test
flutter build apk --release
```

APK 输出：`build\app\outputs\flutter-apk\app-release.apk`。

## 测试

```powershell
flutter test
```

`test/core_test.dart` 覆盖单选、填空空格/大小写、多选漏选算错和题目 JSON 解析。

## 已知限制

- 只做了 Android；没有 iPhone 版本。
- 当前 APK 使用 debug 签名，适合自用/测试；公开分发请改用正式 keystore。
- 未在真实安卓设备/模拟器上安装运行验证（构建机没有连接设备）。
- AI 判分需要网络和用户自己的 API Key；API Key 目前存 SharedPreferences，不是系统安全存储。
