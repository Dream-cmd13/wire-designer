# AI 拆图报价验证服务（首版）

该服务为 `/ai-quote` 管理员/工程师 Tab 提供无状态的图纸分析接口。每次只处理一个产品；接受 PDF / JPG / PNG（最多 5 份，合计最多 20 MiB、6 页），可附加不超过 2000 字的文字说明。PDF 在服务器按最高 180 DPI、长边最多 3200 像素渲染，交给 OpenAI GPT-6.3 Astra 分析；输入同时包含补充说明、数量和工程审核规则。

服务目前从数据库获取调用人的角色及 `pricing_settings`。材料库中的 AI 价格**未做数据库检索或联网核价**，均标 C 级类比估价；金额是内部参考、不可对外，且疑点、缺价、超 5 米、未知长度都隐藏对外售价与订单总价。无原始图纸时不接受纯文字请求。图纸、说明、模型输出、Excel 和历史任务**不会写入数据库或磁盘持久化**；处理临时文件在响应结束时清理。请只上传获准提交给第三方模型的资料。没有 OPENAI_API_KEY 时不会外发模型请求。

## 云服务器配置

1. 在已部署的 HTTPS 站点同源反向代理 `/api/ai-quote` 到 `127.0.0.1:5199`。仅开放 HTTPS 给浏览器；不要将 Flask/Waitress 端口对公网监听。
2. 在服务器克隆与线上前端相同的应用提交，并从项目根目录使用独立虚拟环境安装：

   ```bash
   python3 -m venv /opt/wire-harness-designer/venv
   /opt/wire-harness-designer/venv/bin/pip install -r /opt/wire-harness-designer/server/ai_quote/requirements.txt
   ```

3. 以专用、无登录 shell 的 Linux 服务用户运行：

   ```bash
   cd /opt/wire-harness-designer
   exec /opt/wire-harness-designer/venv/bin/python -m waitress --host=127.0.0.1 --port=5199 --threads=4 server.ai_quote.app:app
   ```

   建议使用 systemd 托管，配 `Restart=on-failure`、`NoNewPrivileges=true`、`PrivateTmp=true`、`ProtectSystem=strict`、`MemoryMax` 和 `TimeoutStopSec`。每个服务进程一次仅处理一个拆图任务。需要 Python 3.11+ 和仓库内 `.agents/skills/harness-bom-quote` 完整目录。若云服务器与前端不在同一主机，代理应通过受保护的内网连接到服务，不能直接照搬下面的回环地址。

4. systemd `EnvironmentFile` 保留在仓库之外（`root:root`、`chmod 600`），只定义：

   ```dotenv
   OPENAI_API_KEY=服务器自己的密钥
   AI_QUOTE_MODEL=gpt-6.3-astra
   SUPABASE_URL=https://项目.supabase.co
   SUPABASE_PUBLISHABLE_KEY=Supabase publishable key
   ```

   严禁将实际值写入仓库、Vite 环境变量、systemd unit 文本、客户端代码或日志。运行身份**不能**读取 Supabase `service_role` / secret key，也不能更改 RLS。

5. Nginx 代理示例（位于现有 HTTPS `server` 中）：

   ```nginx
   location = /api/ai-quote {
       client_max_body_size 21m;
       proxy_connect_timeout 5s;
       proxy_send_timeout 360s;
       proxy_read_timeout 360s;
       proxy_pass http://127.0.0.1:5199;
       proxy_set_header Host $host;
       proxy_set_header X-Forwarded-Proto $scheme;
   }
   ```

   上线前做 `nginx -t`，重载后用登录后的工程师/管理员页面验证。不增设跨域规则或公网 API 端口。前端开发模式已经由 `vite.config.ts` 将此路径代理到 `localhost:5199`。

## 首轮模型验证

先取得获准外发的历史线束图纸和人工确认版 BOM、工艺与实际询价记录，建立固定的脱敏对照集。统计物料及用量、关键规格、工序、图文冲突和工程疑点的识别准确率，以及耗时和费用。记录模型 ID、日期、页码和人工修订。运行 `python -B -m unittest server.ai_quote.test_quote` 使用模拟 API 响应验证权限、流程和 Excel，不能替代模型实测。

国内模型比较留待下一轮，用**同一冻结样本、同一 OCR/图像分辨率/JSON schema/提示词/确定性计价器**复跑。换模型不能绕过人工复核与隐私授权。
