# NTTrang DevOps Final Project

**MERN Todo App | AWS | Infrastructure as Code | CI/CD | Monitoring**

DevOps Capstone thực hiện bởi **NTTrang DevOps (trangnguyen128)**. Đồ án triển khai ứng dụng quản lý công việc MERN từ môi trường local lên AWS EC2, tự động hóa hạ tầng, đóng gói container, triển khai CI/CD và giám sát tài nguyên máy chủ.

- Application: [mern.nguyentrangdevops.com](https://mern.nguyentrangdevops.com)
- Repository: [NTTrang-devops-final-project](https://github.com/trangnguyen128/NTTrang-devops-final-project)
- Container registry: [Backend](https://hub.docker.com/r/trangnguyen128/capstone-mern-backend) | [Frontend](https://hub.docker.com/r/trangnguyen128/capstone-mern-frontend)
- AWS Region: `ap-southeast-1` (Singapore)

## 1. System Architecture

```mermaid
flowchart TB
    DEV["Developer · VS Code / Windows"]
    USER["End User"]
    GIT["GitHub Repository"]
    CF["Cloudflare · DNS · Full strict TLS"]
    HUB["Docker Hub"]
    GHA["GitHub Actions"]
    IAM["AWS IAM Role / OIDC"]
    SSM["AWS Systems Manager"]
    IAC["capstone-infra · Terraform / Ansible"]

    DEV -->|Git push| GIT
    DEV --> IAC
    USER -->|HTTPS| CF
    GIT -->|Webhook POST| CF
    GIT -->|Manual dispatch| GHA
    GHA -->|Build and push| HUB
    GHA -.->|OIDC assume role| IAM
    GHA -->|SSM SendCommand| SSM

    subgraph EC2["AWS EC2 · Ubuntu 24.04 LTS"]
        NGINX["Nginx reverse proxy · TLS"]
        JENKINS["Jenkins · 8080"]
        DEPLOY["Shared deployment script"]

        subgraph APP["Docker Compose · MERN"]
            FE["React + Nginx · 3000"]
            BE["Node.js + Express · 8000"]
            DB[("MongoDB · 27017")]
            VOL[("External mongodb-volume")]
            BE -->|MongoDB protocol| DB
            DB --- VOL
        end

        subgraph MON["Docker Compose · Monitoring"]
            NODE["Node Exporter · 9100"]
            PROM["Prometheus · 9090"]
            GRAF["Grafana · 3001"]
            PROM -->|Scrape host metrics| NODE
            GRAF -->|Query| PROM
        end

        NGINX -->|Frontend /| FE
        NGINX -->|API /api/| BE
        NGINX -->|Webhook POST| JENKINS
        JENKINS -->|Deploy and verify| DEPLOY
        DEPLOY -->|Update| FE
        DEPLOY -->|Update| BE
    end

    CF -->|HTTPS 443| NGINX
    IAC -.->|Provision and configure| EC2
    IAC -.->|Terraform manages role and policy| IAM
    IAC -.->|Terraform manages SSM document| SSM
    SSM -->|Run as ubuntu| DEPLOY
    JENKINS -->|Build and push| HUB
    DEPLOY -->|Pull images| HUB
```

- Người dùng truy cập website qua Cloudflare và Nginx. Root route được chuyển đến frontend; `/api/` đến backend.
- Jenkins nhận webhook từ GitHub qua đúng endpoint `/github-webhook/`. GitHub Actions dùng runner do GitHub quản lý, xác thực AWS bằng OIDC và thực thi deployment qua SSM.
- Cả hai pipeline gọi cùng deployment script, chỉ cập nhật frontend/backend. MongoDB dùng external named volume và không bị recreate trong quá trình triển khai phiên bản ứng dụng.
- Prometheus thu thập metrics của Node Exporter và của chính Prometheus. Grafana đọc metrics từ Prometheus. Phạm vi monitoring là tài nguyên máy chủ, không phải application-level metrics hoặc log aggregation.
- Jenkins, Grafana và Prometheus UI được truy cập qua SSH tunnel, không mở port trực tiếp ra Internet.

## 2. Technology Stack

| Layer | Technology | Purpose |
|---|---|---|
| Frontend | React 18, Nginx | Giao diện Todo App, SPA routing |
| Backend | Node.js 24, Express, Mongoose | API, xác thực JWT, truy cập dữ liệu |
| Database | MongoDB 7.0 | Lưu người dùng và task |
| Containerization | Docker, Docker Compose | Đóng gói ứng dụng, quản lý network và volumes |
| Infrastructure | AWS EC2, Security Group, Terraform | Hạ tầng cloud và cấu hình IAM/SSM cho CI/CD |
| Configuration Management | Ansible | Cài đặt và cấu hình dịch vụ trên EC2 |
| Registry | Docker Hub | Lưu trữ image theo version/revision |
| Reverse Proxy & TLS | Nginx, Cloudflare, Certbot | Routing, DNS và HTTPS |
| CI/CD | Jenkins LTS, GitHub Actions | Build, push, deploy và kiểm tra phiên bản |
| Monitoring | Prometheus, Node Exporter, Grafana | Giám sát CPU, RAM, disk và load máy chủ |

## 3. Repository Structure

```text
NTTrang-devops-final-project/
├── .github/
│   └── workflows/
│       └── deploy.yml
├── backend/
│   ├── Dockerfile
│   ├── .dockerignore
│   ├── .env.example
│   └── ...
├── frontend/
│   ├── Dockerfile
│   ├── .dockerignore
│   ├── mern.nguyentrangdevops.com.conf
│   └── ...
├── infrastructure/
│   ├── Dockerfile
│   ├── compose.yml
│   ├── .dockerignore
│   ├── .gitignore
│   ├── terraform/
│   │   ├── terraform.tf
│   │   ├── main.tf
│   │   ├── github-actions.tf
│   │   ├── capstone-deploy-github-actions.yaml
│   │   └── .terraform.lock.hcl
│   └── ansible/
│       ├── ansible.cfg
│       ├── inventory.example.ini
│       ├── docker.yaml
│       ├── certbot.yaml
│       ├── nginx.yaml
│       ├── jenkins.yaml
│       ├── deploy.yaml
│       ├── monitoring.yaml
│       ├── templates/
│       │   └── mern.conf.j2
│       └── files/
│           ├── capstone-deploy
│           └── monitoring/
│               ├── .env.example
│               ├── .gitignore
│               ├── compose.yml
│               ├── prometheus.yml
│               └── grafana-datasource.yml
├── .gitattributes
├── .gitignore
├── docker-compose.yml
├── Jenkinsfile
└── README.md
```

Các file cấu hình local như `backend/.env`, `.env`, `inventory.local.ini`, `terraform.tfstate` và private key không thuộc repository công khai.

## 4. Prerequisites & Execution Environments

- Windows + VS Code, PowerShell, Git, Docker Desktop (Linux containers).
- AWS account và IAM identity có quyền thích hợp; EC2 key pair `devops`, default VPC/subnet tại Singapore, instance profile `capstone-ec2-ssm-role`, GitHub OIDC provider đã có.
- GitHub repository, Docker Hub account và access token có quyền push vào hai image repositories; domain do người triển khai quản lý, Cloudflare và Certbot DNS plugin.
- Quyền SSH đến EC2 từ IPv4 quản trị đã được cho phép; không chia sẻ private key.

| Môi trường | Công việc |
|---|---|
| VS Code / PowerShell | Chỉnh source, Git, local Docker Compose, quản lý container công cụ |
| `capstone-infra` container | AWS CLI, Terraform và Ansible |
| EC2 / Termius | Kiểm tra dịch vụ, vận hành, chẩn đoán; dùng Vim khi cần chỉnh trực tiếp |
| GitHub, Docker Hub, AWS Console | Kiểm tra repository, pipeline, images và tài nguyên cloud |

## 5. Implementation Roadmap

### Phase 1 — Environment Setup & Local Deployment

Thiết lập môi trường phát triển trên Windows với Git, VS Code và Docker. Ứng dụng MERN sử dụng React cho frontend, Node.js và Express cho backend REST API, MongoDB để lưu trữ dữ liệu.

**Khởi tạo project và kiểm tra môi trường (PowerShell):**

```powershell
git clone https://github.com/trangnguyen128/NTTrang-devops-final-project.git
cd NTTrang-devops-final-project
code .
git status --short --branch
docker version
docker compose version
```

Frontend gọi API tại `http://localhost:8000/api` trong môi trường local và sử dụng đường dẫn `/api` trên domain production. Cấu hình được quản lý trong `frontend/src/Axios/axios.js`.

**Thiết lập biến môi trường cho backend:**

```powershell
if (-not (Test-Path backend/.env)) {
    Copy-Item backend/.env.example backend/.env
}
```

Thiết lập `JWT_SECRET` bằng một chuỗi ngẫu nhiên đủ mạnh để ký và xác minh token JWT. Các biến `GMAIL_USERNAME` và `GMAIL_PASSWORD` phục vụ chức năng gửi email. Khi chạy bằng Docker Compose, `PORT` và `MONGO_URI` được cấu hình để backend kết nối với MongoDB qua mạng nội bộ Docker. File `.env` chứa thông tin nhạy cảm và không được đưa vào repository.

**Kết quả:** Hoàn tất thiết lập môi trường phát triển và kiểm tra ứng dụng MERN trên máy local, tạo nền tảng cho việc đóng gói và triển khai ứng dụng bằng Docker ở Phase 2.

### Phase 2 — Dockerfile & Docker Compose

Hai Dockerfile multi-stage:

- Backend: `node:24-bookworm` cài dependencies production, runtime `node:24-bookworm-slim`, chạy dưới user `node`.
- Frontend: build React bằng Node.js, phục vụ static files bằng `nginx:alpine`.
- `.dockerignore` loại `.env`, dependencies và file không cần thiết khỏi image context.

Compose project: `capstone-project-mern`.

| Service | Host port | Container port |
|---|---|---|
| frontend | `127.0.0.1:3000` | `80` |
| backend | `127.0.0.1:8000` | `8000` |
| mongodb | `127.0.0.1:27017` | `27017` |

Backend đi đến `mongodb://mongodb:27017/mongodb` qua Docker network. MongoDB có health check; ba service có restart policy `unless-stopped`; MongoDB mount external volume `mongodb-volume` vào `/data/db`.

**Local test mới, trên máy không chứa dữ liệu production:**

```powershell
docker volume inspect mongodb-volume
# Nếu volume chưa tồn tại trên máy local mới và chỉ muốn dữ liệu test rỗng:
docker volume create mongodb-volume

$env:APP_IMAGE_TAG = "local-$(git rev-parse --short=12 HEAD)"
docker build -t "trangnguyen128/capstone-mern-backend:$env:APP_IMAGE_TAG" ./backend
docker build -t "trangnguyen128/capstone-mern-frontend:$env:APP_IMAGE_TAG" ./frontend
docker compose pull mongodb
docker compose config -q
docker compose up -d --no-build --pull never --wait
docker compose ps
```

Mở `http://localhost:3000` và kiểm tra UI. Môi trường local có database riêng; không tạo volume rỗng thay thế volume bị thiếu trên EC2 production. Không dùng `docker compose down -v` khi cần giữ dữ liệu. Nếu muốn chạy release đã có thay vì bản local, dùng lệnh pull ở Phase 5.

**Kết quả:** ứng dụng chạy qua Compose, MongoDB data persistence được kiểm tra. Tên project và volume giữ thống nhất giữa các giai đoạn.

### Phase 3 — Infrastructure as Code with Terraform

Terraform provision EC2 `capstone-ec2-1` và security group `capstone-ec2-sg-web` tại `ap-southeast-1a`, default subnet. Cấu hình hiện tại:

- Ubuntu 24.04 LTS, `m7i-flex.large`, root EBS gp3 50 GiB mã hóa.
- IMDSv2 bắt buộc; EC2 có `prevent_destroy`; AMI change được bỏ qua để tránh thay máy do AMI mới.
- Port 22 giới hạn IPv4 quản trị `/32`; port 80/443 cho web. Không mở port database, Jenkins hay monitoring trực tiếp.
- Tái sử dụng key pair, EC2 instance profile và OIDC provider. Terraform quản lý thêm IAM role/policy/attachment và SSM document từ Phase 8. EIP và Cloudflare DNS được cấu hình ở Phase 6, không tuyên bố chúng được Terraform quản lý.

**PowerShell — tạo container công cụ lần đầu:**

```powershell
cd infrastructure
docker compose up -d --build
cd ..
docker exec -it capstone-infra bash
```

Nếu container đã tồn tại, chỉ start khi cần (`docker compose start infra` trong `infrastructure`) rồi dùng `docker exec`. Công cụ Terraform, Ansible và AWS CLI được đóng gói trong image `capstone-infra:1.0`.

**Trong container — xác thực AWS khi cần:**

```bash
aws login --remote --profile capstone --region ap-southeast-1
aws configure set credential_process \
  'aws configure export-credentials --profile capstone --format process' \
  --profile capstone-terraform
aws configure set region ap-southeast-1 --profile capstone-terraform
export AWS_PROFILE=capstone-terraform
aws sts get-caller-identity
```

Sử dụng IAM identity được cấp quyền phù hợp, giữ credentials trong môi trường riêng; không in kết quả `export-credentials` hoặc commit thông tin đăng nhập.

```bash
cd /workspace/terraform
terraform fmt -check
terraform init
terraform validate
terraform plan
```

Khai báo `ssh_ip` bằng IPv4 quản trị thông qua biến local được ignore hoặc nhập khi Terraform yêu cầu. Đọc plan trước khi áp dụng. Trong lần provision ban đầu (trước tích hợp Phase 8), `terraform apply` tạo 2 tài nguyên: EC2 và Security Group. Sau đó plan báo `No changes`.

**Quản lý hạ tầng hiện tại:** Terraform sử dụng state hiện có và AWS identity tương ứng. Kết quả `terraform plan` được đối chiếu với tài nguyên thực tế trước khi thực hiện import hoặc apply. Các tài nguyên IAM/SSM được tích hợp ở Phase 8, với OIDC subject được giới hạn theo repository và branch. Khi triển khai trên tài khoản hoặc repository khác, cần cấu hình lại các thông số tương ứng. `prevent_destroy` hỗ trợ bảo vệ tài nguyên khỏi việc xóa ngoài dự kiến; Terraform state và dữ liệu được quản lý, sao lưu riêng.

### Phase 4 — Configuration Management with Ansible

Ansible tái sử dụng EC2 Terraform đã tạo. Directory: `/workspace/ansible` trong container công cụ. `inventory.example.ini` là mẫu không chứa thông tin đích thực.

**Chuẩn bị một lần:** tạo `inventory.local.ini` riêng từ mẫu, điền `ansible_host` và `expected_private_ip` thực của EC2, `ansible_user=ubuntu`, đường dẫn private key bên trong container. Đưa private key vào container bằng phương thức bảo mật ngoài thư mục source, quyền `0600`; xác minh SSH host key, không tắt host key checking.

```bash
cd /workspace/ansible
ansible -i inventory.local.ini myhosts --list-hosts
ansible -i inventory.local.ini myhosts -m ansible.builtin.ping
ansible-playbook -i inventory.local.ini docker.yaml --syntax-check
# Chỉ áp dụng khi cài đặt lần đầu hoặc có thay đổi đã được kiểm tra:
ansible-playbook -i inventory.local.ini docker.yaml
```

`docker.yaml` cài Docker Engine và Compose plugin, cấu hình quyền cho user triển khai. Kiểm tra trên host:

```bash
ansible -i inventory.local.ini myhosts -b -m command -a 'systemctl is-active docker'
ansible -i inventory.local.ini myhosts -m command -a 'docker compose version'
```

Playbook Nginx và Certbot được sử dụng khi HTTPS được cấu hình ở Phase 6. Các playbook Jenkins, deploy và monitoring được bổ sung theo từng giai đoạn, cho phép quản lý cấu hình theo từng thành phần.

**Kết quả:** lần chạy lại Docker playbook ở Phase 4: `ok=11 changed=0 failed=0`, xác nhận idempotency. Cảnh báo world-writable directory do bind mount Windows có thể khiến Ansible không tự đọc `ansible.cfg`; kiểm tra quyền/SSH host key và sử dụng inventory cụ thể, không bỏ qua vấn đề bảo mật này.

### Phase 5 — Docker Hub & Image Versioning

| Image repository | Baseline tag |
|---|---|
| `trangnguyen128/capstone-mern-backend` | `v1.0.0` |
| `trangnguyen128/capstone-mern-frontend` | `v1.0.0` |
| `mongo` | `7.0` |

Image baseline được build/push trước khi triển khai production. Hai app repositories public để EC2 pull images mà không cần registry credential. Không ghi đè baseline release; CI/CD tạo tag mới theo commit SHA và lần chạy.

| Nguồn build | Image tag format |
|---|---|
| Release ban đầu | `v1.0.0` |
| Jenkins | `sha-<12 SHA>-b<BUILD_NUMBER>` |
| GitHub Actions | `sha-<12 SHA>-gha<RUN_ID>-a<RUN_ATTEMPT>` |

**Ví dụ publish release mới bằng PowerShell — chỉ khi có chủ đích release và chưa có tag:**

```powershell
$tag = "manual-$(git rev-parse --short=12 HEAD)"
$backend = 'trangnguyen128/capstone-mern-backend'
$frontend = 'trangnguyen128/capstone-mern-frontend'
docker login --username trangnguyen128
# Nhập access token ở prompt, không ghi token vào command.
docker build --platform linux/amd64 -t "${backend}:${tag}" ./backend
docker build --platform linux/amd64 -t "${frontend}:${tag}" ./frontend
docker push "${backend}:${tag}"
docker push "${frontend}:${tag}"
docker logout
```

Tag `manual-*` minh họa cách publish, không phải tag được production deployment script chấp nhận. Hai pipeline dùng format riêng và gắn OCI revision label.

**Ví dụ pull baseline release để kiểm tra (không thay phiên bản đang chạy):**

```bash
docker pull trangnguyen128/capstone-mern-backend:v1.0.0
docker pull trangnguyen128/capstone-mern-frontend:v1.0.0
docker pull mongo:7.0
```

**Kết quả:** pull và xác minh image baseline trên EC2 thành công. Jenkins và GitHub Actions về sau publish version riêng, phục vụ truy vết và rollback.

### Phase 6 — AWS EC2 Deployment & Domain Configuration

**EC2 project directory:** `/home/ubuntu/projects/NTTrang-devops-final-project`.

SSH từ Windows khi cần:

```powershell
ssh -i "PATH_TO_PRIVATE_KEY.pem" ubuntu@EC2_ELASTIC_IP
```

Thay đường dẫn và IP bằng giá trị quản trị thực; không commit private key hay thông tin truy cập cá nhân. Chỉ clone một lần nếu project directory chưa có; checkout nhánh release được xác nhận (trong quá trình thực hiện đồ án là `infrastructure`). Không ghi đè working tree production đang có file local.

**Cấu hình triển khai trên EC2:** thiết lập `backend/.env` và biến `APP_IMAGE_TAG` trong file `.env` tại thư mục gốc. Phiên bản release ban đầu sử dụng tag `v1.0.0`. MongoDB sử dụng external volume `mongodb-volume` để lưu trữ dữ liệu độc lập với vòng đời container.

```bash
cd /home/ubuntu/projects/NTTrang-devops-final-project
docker volume inspect mongodb-volume
# Khởi tạo volume khi thiết lập môi trường mới:
# docker volume create mongodb-volume

docker compose config -q
docker compose pull
docker compose up -d --no-build --wait
docker compose ps
```

Các lệnh pull/up ở trên là initial deployment, không phải quy trình cập nhật production bình thường. Dùng shared deployment script hoặc pipeline cho release tiếp theo.

**DNS & TLS:**

1. Gắn Elastic IP hiện có vào đúng EC2 đích sau khi xác minh hạ tầng và ứng dụng. Cloudflare DNS dùng record `mern` trỏ origin EIP. Giữ SSL/TLS mode **Full (strict)**.
2. Từ `capstone-infra`, cài Certbot và Cloudflare DNS plugin bằng `certbot.yaml`. Playbook bật renewal timer nhưng không tự cấp certificate mới.
3. Với certificate chưa được cấp, chuẩn bị Cloudflare DNS token giới hạn zone; giữ file credentials riêng trên EC2, owner root, mode `0600`. Ví dụ lệnh cấp chứng chỉ lần đầu (thay đường dẫn placeholder bằng file riêng đã chuẩn bị):

```bash
sudo certbot certonly --dns-cloudflare \
  --dns-cloudflare-credentials /ABSOLUTE/PRIVATE/PATH/cloudflare.ini \
  --dns-cloudflare-propagation-seconds 60 \
  -d mern.nguyentrangdevops.com
```

4. Từ container chạy `nginx.yaml` sau khi certificate hợp lệ; playbook kiểm tra certificate/hostname, render template, validate Nginx và rollback cấu hình nếu thất bại.

```bash
cd /workspace/ansible
ansible-playbook -i inventory.local.ini certbot.yaml
# Sau khi certificate hợp lệ trên đúng host:
ansible-playbook -i inventory.local.ini nginx.yaml
```

**Kiểm tra trên EC2:**

```bash
sudo nginx -t
systemctl is-active nginx
systemctl is-active certbot.timer
curl -fsS -o /dev/null -w 'HTTPS: HTTP %{http_code}\n' https://mern.nguyentrangdevops.com
```

Nginx host chuyển `/` đến port 3000, `/api/` đến 8000, `/github-webhook/` POST đến Jenkins localhost. Certbot renewal hook reload Nginx sau khi certificate được gia hạn thành công.

**Kết quả:** ứng dụng hoạt động qua HTTPS với Cloudflare Full (strict), Nginx reverse proxy và chứng chỉ TLS hợp lệ. MongoDB lưu trữ dữ liệu trên external volume.

### Phase 7 — Jenkins for CI/CD Pipeline

`infrastructure/ansible/jenkins.yaml` cài Java và Jenkins LTS, cấu hình Jenkins bind `127.0.0.1:8080`. `deploy.yaml` cài script và quyền thực thi có phạm vi xác định. Jenkins UI có xác thực riêng.

**Thiết lập lần đầu trong container công cụ:**

```bash
cd /workspace/ansible
ansible-playbook -i inventory.local.ini jenkins.yaml
ansible-playbook -i inventory.local.ini deploy.yaml
ansible-playbook -i inventory.local.ini nginx.yaml
```

**Jenkins job configuration:**

- Job: `NTTrang-devops-final-project`, Pipeline script from SCM, repository này, `Jenkinsfile`.
- Branch specifier: cấu hình nhánh Git được sử dụng cho CI/CD và đồng bộ với nhánh phát hành đã được cấp quyền.
- Credentials ID `dockerhub-credentials`: Docker Hub username + PAT; `github-webhook-secret`: Secret text trùng GitHub webhook shared secret. Không ghi giá trị bí mật vào repository.
- Trigger: GitHub hook trigger for GITScm polling. Webhook URL `https://mern.nguyentrangdevops.com/github-webhook/`, push events, content type `application/json`, shared secret. Không mở Jenkins UI ra Internet.
- Jenkins chạy trên EC2 production và có quyền Docker group (tương đương quyền quản trị cao); chỉ build source tin cậy, không cho PR không tin cậy chạy trên production host.

```mermaid
flowchart LR
    A[GitHub Push] --> B[Checkout]
    B --> C[Build Backend]
    C --> D[Build Frontend]
    D --> E[Push Docker Images]
    E --> F[Deploy and Verify]
    F --> G[EC2]
```

Pipeline tạo tag từ SHA + build number, build Linux amd64, push hai image, rồi gọi `/usr/local/sbin/capstone-deploy` dưới user `ubuntu`. `disableConcurrentBuilds()` ngăn các Jenkins build chạy đồng thời.

#### Shared Deployment & Rollback

Deployment script được quản lý tại `infrastructure/ansible/files/capstone-deploy` và được Ansible cài đặt vào `/usr/local/sbin/capstone-deploy`.

1. Kiểm tra tag có format Jenkins/GitHub Actions hợp lệ; lấy deployment lock `flock` dưới cùng HOME của user `ubuntu`.
2. Xác nhận backend/frontend đang dùng cùng tag, rollback images tồn tại và MongoDB healthy; ghi nhận MongoDB container ID.
3. Pull hai image mới. Chạy `docker compose up` với `--no-deps` chỉ cho backend/frontend, không recreate database.
4. Kiểm tra origin HTTPS HTTP 200, protected API trả 401 khi không có token, MongoDB healthy và giữ nguyên ID; cập nhật `APP_IMAGE_TAG` trong `.env` bằng thao tác atomic sau khi thành công.
5. Nếu deployment/health check thất bại, thử deploy lại tag trước và trả lỗi. Không tự git pull; thay đổi cấu hình được đồng bộ riêng. Duy trì các image cần thiết cho quá trình rollback.

**Kết quả:** Jenkins build tự động sau GitHub push, 5 stages xanh. Rollback được kiểm thử bằng lỗi mô phỏng, giữ tag trước, MongoDB ID và HTTPS 200; không tuyên bố zero-downtime hoặc bảo đảm mọi kịch bản lỗi. Idempotency playbooks Jenkins/deploy/Nginx: `ok=31 changed=0 failed=0`.

### Phase 8 — GitHub Actions for CI/CD Workflows

Workflow: `.github/workflows/deploy.yml`.

- `workflow_dispatch`: chạy thủ công trên nhánh được cho phép. Jenkins vẫn tự động khi push.
- GitHub-hosted runner `ubuntu-24.04`; không đặt self-hosted runner của repo public trên máy production.
- Build/push image Linux amd64 với tag riêng; AWS OIDC cấp credentials ngắn hạn; SSM document thực thi shared deployment script dưới user `ubuntu`.
- `concurrency` trong workflow và lock chung trong script giúp ngăn deployment đồng thời; vẫn chủ động chạy tuần tự để tránh tranh chấp thứ tự release.

| Repository configuration | Type | Purpose |
|---|---|---|
| `DOCKERHUB_TOKEN` | Secret | Push images |
| `AWS_ROLE_ARN` | Variable | IAM role cho GitHub OIDC |
| `EC2_INSTANCE_ID` | Variable | Đúng EC2 do Terraform quản lý |

Terraform source: `github-actions.tf` và `capstone-deploy-github-actions.yaml`. IAM role `capstone-github-actions-role`, policy `capstone-github-actions-deploy-policy` và SSM document `capstone-deploy-github-actions` được tái sử dụng và import vào state. Trust policy giới hạn đúng repository, branch và audience `sts.amazonaws.com`; `ssm:SendCommand` giới hạn document và instance đích; `ssm:GetCommandInvocation` dùng theo dõi kết quả. Instance phải có SSM Agent và instance profile thích hợp.

```mermaid
flowchart LR
    A[Manual workflow dispatch] --> B[Build and push images]
    B --> C[AWS OIDC]
    C --> D[SSM SendCommand]
    D --> E[Shared deployment script]
    E --> F[Health checks and result]
```

Sau khi thiết lập variables/secrets và đối chiếu IAM branch guard, vào **GitHub → Actions → Capstone CI/CD - GitHub Actions → Run workflow**, chọn đúng nhánh release. Chỉ chạy khi Jenkins idle. Không đưa AWS access key dài hạn hay SSH private key vào GitHub Actions.

**Kết quả Phase 8:** Terraform import 4 tài nguyên, `0 added, 2 changed, 0 destroyed`; plan sau apply báo `No changes`. Jenkins và GitHub Actions Run #2 đều thành công. GitHub Actions chạy khoảng 1m37s; backend và frontend sử dụng cùng release tag; MongoDB healthy, chức năng đăng nhập và truy xuất danh sách công việc hoạt động. Deploy playbook chạy lại `ok=5 changed=0 failed=0`.

### Phase 9 — Monitoring with Prometheus & Grafana

Monitoring chạy tách khỏi MERN, tại `/opt/capstone-monitoring`, Compose project `capstone-monitoring`.

| Service | Image | Bind address |
|---|---|---|
| Prometheus | `prom/prometheus:v3.17.0` | `127.0.0.1:9090` |
| Grafana | `grafana/grafana:13.4.1-ubuntu` | `127.0.0.1:3001` |
| Node Exporter | `quay.io/prometheus/node-exporter:v1.13.1` | `127.0.0.1:9100` |

Các container dùng host network và restart policy `unless-stopped`. Node Exporter đọc root filesystem host ở chế độ read-only. Prometheus scrape mỗi 15 giây, retention tối đa 7 ngày hoặc 2 GB theo cấu hình. Hai named volumes `prometheus_data`, `grafana_data` giữ metrics/dashboard. Grafana datasource Prometheus được provision tự động.

**PowerShell — kiểm tra Compose mẫu (không tiết lộ password thật):**

```powershell
docker compose --env-file infrastructure/ansible/files/monitoring/.env.example -f infrastructure/ansible/files/monitoring/compose.yml config -q
```

**Container công cụ — triển khai lần đầu hoặc khi có thay đổi hợp lệ:**

```bash
cd /workspace/ansible
ansible-playbook -i inventory.local.ini monitoring.yaml --syntax-check
ansible-playbook -i inventory.local.ini monitoring.yaml
```

Playbook xác nhận target, copy configurations, tạo Grafana admin password ngẫu nhiên một lần trong `.env` mode `0600`, khởi động stack và chờ endpoint ready. Chỉ recreate monitoring containers khi có thay đổi cấu hình; không ảnh hưởng đến các container MERN.

**Truy cập quản trị từ Windows qua SSH tunnel (giữ terminal mở):**

```powershell
ssh -i "PATH_TO_PRIVATE_KEY.pem" -o ExitOnForwardFailure=yes -N -L 127.0.0.1:8080:127.0.0.1:8080 -L 127.0.0.1:3001:127.0.0.1:3001 -L 127.0.0.1:9090:127.0.0.1:9090 ubuntu@EC2_ELASTIC_IP
```

- Jenkins: `http://localhost:8080`
- Grafana: `http://localhost:3001` (đăng nhập bằng tài khoản riêng của quản trị viên)
- Prometheus targets: `http://localhost:9090/targets`

Trong Grafana, import dashboard community **Node Exporter Full**, ID `1860`, chọn datasource Prometheus. Dashboard được import thủ công và giữ trong Grafana persistent volume; datasource được Ansible provision, không nhầm lẫn với tự động provision dashboard JSON.

**Kiểm tra trên EC2:**

```bash
curl -fsS http://127.0.0.1:9090/-/ready
curl -fsS http://127.0.0.1:9090/api/v1/query?query=up
curl -fsS http://127.0.0.1:3001/api/health
curl -fsS -o /dev/null http://127.0.0.1:9100/metrics
```

**Kết quả:** Ansible lần đầu `ok=8 changed=4 failed=0`, chạy lại `ok=8 changed=0 failed=0`. Hai Prometheus targets `prometheus` và `node-exporter` UP. Grafana hiển thị CPU, memory, filesystem và load EC2; monitoring vẫn Running sau Jenkins deploy. Không triển khai Alloy/Loki/cAdvisor hoặc app-specific instrumentation trong phạm vi đồ án này.

## 6. Bảo mật và quản lý truy cập

| Cổng / thành phần | Kiểm soát truy cập |
|---|---|
| SSH 22 | IPv4 quản trị được cho phép; private key không chia sẻ |
| HTTP 80 / HTTPS 443 | Web public; HTTP redirect sang HTTPS |
| Jenkins 8080 | Loopback + SSH tunnel; webhook POST qua Nginx, shared secret |
| Frontend 3000 / Backend 8000 | Loopback; truy cập website đi qua reverse proxy |
| MongoDB 27017 | Loopback host + Docker network, external persistent volume |
| Monitoring 9090 / 3001 / 9100 | Loopback; UI qua SSH tunnel |
| AWS CI/CD | OIDC + SSM, giới hạn đích triển khai |

- Git ignore secrets, `.env`, private keys, AWS credentials, Terraform state/plan, local inventory và database backups. `.env.example` chỉ chứa template; `.dockerignore` loại secret files khỏi build context.
- Sử dụng `.gitattributes` để giữ LF cho shell scripts và cấu hình DevOps; giữ một shared deployment script chính thức.
- Cloudflare Full (strict) và chứng chỉ TLS hợp lệ tại origin; Certbot renewal timer và reload hook. Token được lưu trữ riêng và không xuất hiện trong Git repository hoặc nhật ký thực thi.
- MongoDB hiện giới hạn kết nối mạng, chưa bật database authentication trong cấu hình đồ án. Không sử dụng dữ liệu nhạy cảm thật khi chưa hoàn thiện authentication, backup/restore và các kiểm soát production khác.
- GitHub Actions được kích hoạt thủ công, Jenkins tự động theo nhánh tin cậy. Hai pipeline triển khai tuần tự, sử dụng chung deployment lock để kiểm soát việc cập nhật ứng dụng.

## 7. Kiểm thử hệ thống

### Kiểm tra dịch vụ trên EC2

```bash
hostname
cd /home/ubuntu/projects/NTTrang-devops-final-project
git status --short --branch
git rev-parse --short HEAD
docker compose ps
docker ps --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}'
grep '^APP_IMAGE_TAG=' .env
docker inspect mongodb --format '{{.Id}} {{.State.Health.Status}}'
docker inspect mongodb --format '{{range .Mounts}}{{.Name}} -> {{.Destination}}{{end}}'
systemctl is-active jenkins
curl -fsS -o /dev/null -w 'Website: HTTP %{http_code}\n' https://mern.nguyentrangdevops.com
curl -sS -o /dev/null -w 'Protected API: HTTP %{http_code}\n' https://mern.nguyentrangdevops.com/api/task/getTask
curl -fsS http://127.0.0.1:9090/-/ready
curl -fsS http://127.0.0.1:3001/api/health
```

### Kiểm tra cấu hình bằng capstone-infra

```bash
cd /workspace/terraform
terraform fmt -check
terraform validate
# Dùng state/credentials hiện có và kiểm tra kỹ plan trước mọi apply.
terraform plan

cd /workspace/ansible
ansible-playbook -i inventory.local.ini --syntax-check docker.yaml nginx.yaml certbot.yaml jenkins.yaml deploy.yaml monitoring.yaml
bash -n files/capstone-deploy
```

### Kết quả kiểm thử ngày 02/01/2027

| Hạng mục | Kết quả |
|---|---|
| Docker Compose | Các container hoạt động; kiểm tra lưu trữ dữ liệu bằng volume thành công |
| Terraform | Khởi tạo 2 tài nguyên; lần kiểm tra tiếp theo không có thay đổi |
| Terraform IAM/SSM | 4 imported, 0 added, 2 changed, 0 destroyed; plan tiếp theo không có thay đổi |
| Ansible Docker idempotency | ok=11, changed=0, failed=0 |
| Jenkins pipeline | Build #4 thành công, 5 stages, khoảng 41 giây |
| GitHub Actions pipeline | Run #2 thành công, khoảng 1 phút 37 giây |
| Rollback | Khôi phục image tag trước đó khi mô phỏng lỗi triển khai; MongoDB không thay đổi |
| Monitoring deployment | ok=8, changed=4, failed=0 |
| Monitoring idempotency | ok=8, changed=0, failed=0 |
| Prometheus + Grafana | Hai targets UP; Grafana health OK |
| Website | Phản hồi HTTP 200 qua HTTPS |
| MongoDB | Healthy; container ID và external volume được duy trì khi cập nhật ứng dụng |
| Kiểm thử ứng dụng | Đăng nhập và truy xuất danh sách công việc thành công |
| Kiểm tra cú pháp | Terraform fmt/validate, 6 Ansible playbook và Bash script hợp lệ |

Phạm vi kiểm thử bao gồm kiểm tra trạng thái dịch vụ, HTTPS, xác thực API, truy xuất dữ liệu và quy trình triển khai. Kiểm tra HTTP 401 xác nhận cơ chế bảo vệ API khi không cung cấp token, không thay thế kiểm thử tích hợp toàn bộ ứng dụng. Kiểm thử unit/integration đầy đủ, khôi phục dữ liệu và chu kỳ dừng/khởi động lại EC2 chưa nằm trong kết quả nghiệm thu này.

## 8. Vận hành và xử lý sự cố

| Hiện tượng | Hướng kiểm tra |
|---|---|
| Website trả HTTP 502 | Kiểm tra `docker compose ps`, `systemctl is-active docker`, `sudo nginx -t`, địa chỉ origin và các cổng loopback |
| MERN dừng sau khi EC2 khởi động lại | Kiểm tra restart policy và sử dụng `docker compose start --wait --wait-timeout 90` để khởi động các container hiện có |
| Không kết nối được SSH | Kiểm tra EIP, trạng thái EC2, IPv4 nguồn được cấp quyền trong Security Group, private key và SSH host key |
| Không truy cập được Jenkins | Kiểm tra SSH tunnel, `systemctl is-active jenkins`, cổng 8080 loopback và trạng thái webhook |
| GitHub Actions bị bỏ qua hoặc từ chối quyền | Kiểm tra nhánh triển khai, điều kiện workflow, OIDC subject, `AWS_ROLE_ARN`, `EC2_INSTANCE_ID`, SSM managed node và document version |
| Triển khai ứng dụng thất bại | Kiểm tra log pipeline, kết quả rollback, image dự phòng, trạng thái MongoDB và `APP_IMAGE_TAG` |
| Monitoring target DOWN | Kiểm tra trạng thái container, endpoint nội bộ, targets trong `prometheus.yml` và datasource Grafana |
| Terraform plan có thay đổi ngoài dự kiến | Đối chiếu AWS profile, state, workspace và tài nguyên đích trước khi apply |
| Ansible cảnh báo quyền thư mục mount | Kiểm tra quyền thư mục cấu hình, inventory đích và SSH host key trước khi chạy playbook |

### Sao lưu MongoDB

Sao lưu database trên EC2 bằng công cụ MongoDB, lưu archive trong thư mục riêng ngoài repository:

```bash
umask 077
mkdir -p "$HOME/capstone-backups"
backup="$HOME/capstone-backups/mongodb-$(date +%Y%m%d-%H%M%S).archive.gz"
docker exec mongodb mongodump --db mongodb --archive --gzip > "$backup" && test -s "$backup"
```

Kiểm tra mã thoát của lệnh sao lưu và tính toàn vẹn của archive. Khả năng phục hồi cần được xác minh trên một database thử nghiệm độc lập. Các file sao lưu được lưu trữ riêng, không đưa vào Git repository; quy trình khôi phục trên production cần được kiểm tra trước khi thực hiện.

## Tài liệu tham khảo

- [Docker Compose](https://docs.docker.com/compose/)
- [Terraform](https://developer.hashicorp.com/terraform/docs)
- [Ansible](https://docs.ansible.com/)
- [Jenkins Pipeline](https://www.jenkins.io/doc/book/pipeline/)
- [GitHub Actions](https://docs.github.com/actions)
- [AWS Systems Manager](https://docs.aws.amazon.com/systems-manager/)
- [Prometheus](https://prometheus.io/docs/)
- [Grafana](https://grafana.com/docs/grafana/)

---

**NTTrang DevOps — DevOps Capstone Project**
