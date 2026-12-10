# extras

这里放和 Godot 项目无关、但要一起发布到 GitHub Pages 的网页小游戏。

- `.gdignore` 让 Godot 忽略这个文件夹（不会被导入或打包）。
- `tools/deploy_web.sh` 部署时会把这里的每个子文件夹复制到网站根目录，例如 `extras/volleyball/` → https://yen2147.github.io/cosmic-customer-support/volleyball/

| 文件夹 | 内容 | 源码仓库 |
|---|---|---|
| `volleyball/` | 方块排球 Cube Volley（3D 排球网页游戏，`npm run build` 打包后的版本） | yen2147/volleyball-3d-game |
