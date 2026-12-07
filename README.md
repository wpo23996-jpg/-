# 灶台乱斗 (Godot 4.3 完整源码包 V1)

## 快速使用
1. 解压后将全部文件推送到你的 GitHub 仓库根目录（覆盖旧版杂乱测试文件）。
2. 自动触发 `.github/workflows/ci_test_and_ios.yml`（使用 `ubuntu-latest` + Godot 4.3 缓存，不烧 10 倍 macOS 额度）。
3. 将 `.glb` 模型放入 `assets/zt/` 即可自动热替换进主大厅和 3D 战场。
4. 需要打 iOS 包（IPA）时，在 GitHub Actions 里手动点击 `Run workflow` 并开启 `build_ios`。
