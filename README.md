# PulseBoard — EC2 CI/CD Pipeline

**AWS Developer Tools Practical 1**
A static DevOps dashboard automatically built and deployed to an EC2 instance using a full **CodeCommit → CodePipeline → CodeBuild → CodeDeploy → EC2 (Nginx)** pipeline.

---

## 🏗️ Architecture

```
Developer (Windows laptop, Git)
        |
        v
   CodeCommit  (source)
        |
        v
   CodePipeline (orchestrator)
        |
        v
   CodeBuild
      |-- install
      |-- pre_build -> run tests/test.sh
      |-- build
      |-- post_build
        |
        v
   S3 (pipeline artifact store)
        |
        v
   CodeDeploy
      |-- BeforeInstall   -> stop.sh
      |-- AfterInstall    -> install.sh
      |-- ApplicationStart-> start.sh
      |-- ValidateService -> validate.sh
        |
        v
   EC2 Instance (Ubuntu + Nginx)
        |
        v
   Browser -> http://<EC2-Public-IP>
```

---

## 📁 Project structure

```
pulseboard-ec2-cicd/
├── index.html
├── style.css
├── script.js
├── buildspec.yml
├── appspec.yml
├── tests/
│   └── test.sh
├── scripts/
│   ├── install.sh
│   ├── start.sh
│   ├── stop.sh
│   └── validate.sh
└── README.md
```

---

## ✅ Prerequisites

- AWS account with console access
- Windows laptop with:
  - [Git for Windows](https://git-scm.com/download/win) installed
  - AWS CLI v2 installed (`aws --version` to check) — optional but useful
- Basic familiarity with the AWS Console

You do **not** need Docker or Kubernetes for this practical — that comes in Practicals 2 and 3.

---

## STEP 1 — Create IAM Roles (do this first)

You need **3 roles**: one for CodeBuild, one for CodeDeploy, one for the EC2 instance.

### 1.1 CodeBuild service role
1. Go to **IAM → Roles → Create role**
2. Trusted entity: **AWS service**
3. Use case: **CodeBuild**
4. Click Next, attach policy: `AWSCodeBuildDeveloperAccess` (or let CodeBuild auto-create a role later — see Step 5, either approach works)
5. Name it: `PulseBoard-CodeBuild-Role`
6. Create role

### 1.2 CodeDeploy service role
1. **IAM → Roles → Create role**
2. Trusted entity: **AWS service**
3. Use case: **CodeDeploy**
4. Attach policy: `AWSCodeDeployRole` (auto-suggested)
5. Name it: `PulseBoard-CodeDeploy-Role`
6. Create role

### 1.3 EC2 instance role (so EC2 can talk to CodeDeploy/S3)
1. **IAM → Roles → Create role**
2. Trusted entity: **AWS service** → **EC2**
3. Attach policies:
   - `AmazonEC2RoleforAWSCodeDeploy`
   - `AmazonSSMManagedInstanceCore` (optional, lets you use Session Manager instead of SSH keys)
4. Name it: `PulseBoard-EC2-Role`
5. Create role

---

## STEP 2 — Launch the EC2 instance

1. Go to **EC2 → Instances → Launch instance**
2. Name: `PulseBoard-Web-Server`
3. AMI: **Ubuntu Server 22.04 LTS**
4. Instance type: `t2.micro` (free tier)
5. Key pair: create a new key pair (e.g. `pulseboard-key`), download the `.pem` file and keep it safe (needed if you want to SSH in from Windows via PuTTY or `ssh` in PowerShell)
6. Network settings → Edit:
   - Allow **SSH (port 22)** from "My IP"
   - Allow **HTTP (port 80)** from Anywhere (0.0.0.0/0)
7. Advanced details → **IAM instance profile** → select `PulseBoard-EC2-Role`
8. Advanced details → **User data** — paste this so the CodeDeploy agent installs automatically on boot:

```bash
#!/bin/bash
apt-get update -y
apt-get install -y ruby-full wget nginx
cd /home/ubuntu
wget https://aws-codedeploy-us-east-1.s3.us-east-1.amazonaws.com/latest/install
chmod +x ./install
./install auto
systemctl start codedeploy-agent
systemctl enable codedeploy-agent
systemctl start nginx
systemctl enable nginx
```

> ⚠️ Replace `us-east-1` in the URL with your actual AWS region if different. Region-specific bucket names are listed in the [CodeDeploy agent docs](https://docs.aws.amazon.com/codedeploy/latest/userguide/resource-kit.html#resource-kit-bucket-names).

9. **Add a tag** on the instance (important — CodeDeploy will target EC2 by tag):
   - Key: `Environment`  Value: `PulseBoard-Dev`
10. Launch the instance.
11. Once running, copy its **Public IPv4 address** — you'll use it to view the site later.

---

## STEP 3 — Create the CodeCommit repository

1. Go to **CodeCommit → Repositories → Create repository**
2. Repository name: `pulseboard-ec2-cicd`
3. Create repository

### 3.1 Set up Git credentials on your Windows laptop
Easiest method — **HTTPS Git credentials**:
1. Go to **IAM → Users → (your user) → Security credentials**
2. Scroll to **HTTPS Git credentials for AWS CodeCommit** → **Generate credentials**
3. Download the generated username/password (you'll paste these when Git prompts you)

### 3.2 Clone the repo locally (PowerShell or Git Bash)
```bash
git clone https://git-codecommit.<your-region>.amazonaws.com/v1/repos/pulseboard-ec2-cicd
cd pulseboard-ec2-cicd
```
When prompted, paste the HTTPS Git credentials username/password from step 3.1.

### 3.3 Add all the project files
Copy in `index.html`, `style.css`, `script.js`, `buildspec.yml`, `appspec.yml`, the `scripts/` folder, and the `tests/` folder (all provided above/attached).

```bash
git add .
git commit -m "Initial commit - PulseBoard app with CI/CD configs"
git push origin main
```

---

## STEP 4 — Create the CodeDeploy Application & Deployment Group

1. Go to **CodeDeploy → Applications → Create application**
2. Application name: `PulseBoard-App`
3. Compute platform: **EC2/On-premises**
4. Create application

### 4.1 Create deployment group
1. Inside the app → **Create deployment group**
2. Name: `PulseBoard-DeployGroup`
3. Service role: `PulseBoard-CodeDeploy-Role`
4. Deployment type: **In-place**
5. Environment configuration: **Amazon EC2 instances**
   - Tag key: `Environment`  Tag value: `PulseBoard-Dev` (matches Step 2.9)
6. Deployment settings: `CodeDeployDefault.AllAtOnce`
7. Disable load balancer (not used in this practical)
8. Create deployment group

---

## STEP 5 — Create the CodeBuild Project

1. Go to **CodeBuild → Build projects → Create build project**
2. Project name: `PulseBoard-Build`
3. Source provider: **AWS CodeCommit**
4. Repository: `pulseboard-ec2-cicd`, branch: `main`
5. Environment:
   - Managed image, OS: **Ubuntu**
   - Runtime: **Standard**
   - Image: latest available
   - Service role: **Existing role** → `PulseBoard-CodeBuild-Role`
6. Buildspec: **Use a buildspec file** (it will read `buildspec.yml` from the repo root)
7. Artifacts: leave as **No artifacts** here — CodePipeline will manage artifacts between stages
8. Create build project

You can test it standalone with **Start build** — check the logs to confirm `tests/test.sh` runs and passes.

---

## STEP 6 — Create the CodePipeline

1. Go to **CodePipeline → Create pipeline**
2. Pipeline name: `PulseBoard-Pipeline`
3. Service role: **New service role** (let it auto-create with correct permissions)
4. Next

### 6.1 Source stage
- Source provider: **AWS CodeCommit**
- Repository: `pulseboard-ec2-cicd`
- Branch: `main`
- Change detection: Amazon CloudWatch Events (default)

### 6.2 Build stage
- Build provider: **AWS CodeBuild**
- Project: `PulseBoard-Build`

### 6.3 Deploy stage
- Deploy provider: **AWS CodeDeploy**
- Application name: `PulseBoard-App`
- Deployment group: `PulseBoard-DeployGroup`

5. Review and **Create pipeline**

The pipeline will run automatically the first time. Watch each stage go green: **Source → Build → Deploy**.

---

## STEP 7 — Verify the deployment

1. Open a browser and go to `http://<EC2-Public-IP>`
2. You should see the **PulseBoard dashboard** with the live clock and pipeline stage checklist.

---

## STEP 8 — Test the full loop (this is the important part)

1. On your laptop, edit `script.js` or `style.css` (e.g. change the accent color or add a line).
2. Commit and push:
   ```bash
   git add .
   git commit -m "Update dashboard styling"
   git push origin main
   ```
3. Go to **CodePipeline** — it will automatically trigger within ~1 minute.
4. Watch it go through **Source → Build → Deploy** again.
5. Refresh `http://<EC2-Public-IP>` — your change should appear with **zero manual deployment steps**.

---

## STEP 9 — Break the tests on purpose (teaching moment)

1. In `tests/test.sh`, temporarily rename a check so it looks for a file that doesn't exist, e.g. `FILES=("index.html" "style.css" "script.js" "missing.js")`.
2. Push the change.
3. Watch the **Build** stage fail in CodePipeline, and confirm **Deploy never runs**.
4. Revert the change and push again to restore the working pipeline.

This demonstrates the core DevOps principle: **broken code never reaches production.**

---

## 🧠 Concepts covered in this practical

- CodeCommit as a Git-based source repository
- CodeBuild phases: install / pre_build / build / post_build
- Running automated tests as a pipeline gate
- CodeDeploy application, deployment group, and lifecycle hooks (`BeforeInstall`, `AfterInstall`, `ApplicationStart`, `ValidateService`)
- `appspec.yml` structure
- CodePipeline as the orchestrator tying Source → Build → Deploy together
- EC2 + IAM instance profiles + Nginx
- Tag-based deployment targeting

---

## Next practical

**Practical 2 — ContainerDeck: ECS Fargate CI/CD** will take this same idea and containerize it with Docker, push to ECR, and deploy to ECS Fargate behind an Application Load Balancer.
