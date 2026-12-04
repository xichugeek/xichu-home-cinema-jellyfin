西楚极客 E113　家庭影院 · Jellyfin 10.11.11

三步上手
1　将 ZIP 完整解压到固定的本机目录。启动 Docker Desktop（Linux 容器，Compose 支持 --wait）。双击 01_检查环境.bat，看到绿色通过后继续。首次运行会复制 .env.example 为 .env。电影放入 media/movies，剧集放入 media/shows。外部现有目录可写 D:/家庭电影，修改后重新自检。
2　双击 02_启动家庭影院.bat。首次联网下载镜像，根据网络速度可能需要数分钟。出现 healthy 后打开 http://localhost:8096。选择简体中文，创建自己的管理员并设置独立密码，添加“电影”媒体库，文件夹选 /media/movies。只启用所需的远程访问，保持自动端口映射关闭。用同名 .zh.srt 配中文字幕，扫描媒体库后在播放器中选择中文字幕。
3　同一家庭网络的电视或手机在 Jellyfin 客户端或兼容浏览器中填 http://旧电脑局域网地址:8096；两台设备须能相互访问。外出时让旧电脑与手机都接入获准的同一 Tailscale 网络，在手机关闭 Wi-Fi 后输入 http://100.x.y.z:8096，将占位地址换为旧电脑的 Tailscale IPv4。访问须符合组网访问规则及本机入站规则。避免在路由器上转发 8096 到公网。Tailscale 可能直连或经中继。

使用与维护
停止用 03_安全停止.bat。重启用 02。请固定解压位置，保留 data/config、data/cache 及 media。定期在停机后备份 data/config 与自己的影片。媒体以 :ro 挂载，Jellyfin 不能通过容器删改原片，宿主机仍可管理文件。改端口后请同步替换所有访问地址的端口。
建议从 H.264 + AAC 的 MP4 开始。客户端可直接播放时服务端负担较轻；不支持的编码或字幕格式可能触发转码。此 Windows Docker 包没有映射 GPU；Jellyfin 官方指出 Windows 容器宿主不属于其支持平台，硬件加速存在限制。多路播放和高码率视频需要实测。外网流畅度取决于家庭可用上行、移动网络、实际连接路径与片源码率。例如两路各 8 Mb/s，光视频流合计约 16 Mb/s，另需留出开销及峰值余量。分辨率本身不能决定码率。
Windows PowerShell 5.1 或 pwsh 可运行 .\cinema.ps1 Check、Start 或 Stop；双击入口在显示结果后等待按键。自动化可在批处理文件名后加 --batch。
官方资料
https://jellyfin.org/docs/general/installation/container/
https://jellyfin.org/downloads/clients/
https://tailscale.com/docs/reference/connection-types
