# GitHub publish

推荐仓库名：**`umi-lineageos24-sukisu-nova-first`**

备选：

- `umi-lineageos24-sukisu-nova`
- `umi-lineageos24-sukisu-nova-archive`
- `umi-los24-sukisu-nova-first`

## 1. 登录

```bash
gh auth login
```

当前这台机器上的 `gh` **未登录**；登录后执行下面命令。

## 2. 创建并推送仓库

在仓库根目录：

```bash
gh repo create umi-lineageos24-sukisu-nova-first --public --source=. --remote=origin --push
```

如果已经手动创建了空仓库：

```bash
git remote add origin https://github.com/<OWNER>/umi-lineageos24-sukisu-nova-first.git
git branch -M main
git push -u origin main
```

## 3. 创建 release

```bash
gh release create v1.0.0 \
  release/umi-lineageos24-sukisu-nova-first-modules-v1.0.0.zip \
  release/boot_kp_sukisu2.img \
  release/boot_stable_20261212.img \
  release/Image-umi-lineageos24-sukisu-nova-first \
  release/SHA256SUMS.txt \
  --title "umi-lineageos24-sukisu-nova-first v1.0.0" \
  --notes-file RELEASE_NOTES.md
```

`release/boot_*.img` 是 128MB 级文件，不要 `git add`；作为 release assets 上传即可。仓库里的 `.gitignore` 已经排除了它们。

## 4. 发布后检查

```bash
gh release view v1.0.0
```

确认 assets 有：

```text
umi-lineageos24-sukisu-nova-first-modules-v1.0.0.zip
boot_kp_sukisu2.img
boot_stable_20261212.img
SHA256SUMS.txt
```

下载 zip 后核对：

```bash
sha256sum -c SHA256SUMS.txt
```
