# How to Run — Complete Guide

A step-by-step guide for setting up, running, and maintaining the DevSecOps Security Pipeline from a clean Linux (Ubuntu) machine. Written for Parrot OS / Ubuntu; commands are Debian-based (`apt`).

---

## 1. Linux Prerequisites

```bash
sudo apt update && sudo apt upgrade -y
sudo apt install -y curl git build-essential ca-certificates
```

## 2. Python Installation

```bash
sudo apt install -y python3 python3-pip python3-venv
python3 --version   # should be 3.10+ (project targets 3.12)
```

## 3. Docker Installation

```bash
curl -fsSL https://get.docker.com -o get-docker.sh
sudo sh get-docker.sh
sudo usermod -aG docker $USER
newgrp docker
docker --version
```

## 4. Docker Compose Installation

Modern Docker Engine ships the Compose plugin automatically. Verify it:

```bash
docker compose version
```

If missing:

```bash
sudo apt install -y docker-compose-plugin
```

## 5. Git Clone

```bash
git clone https://github.com/<your-username>/devsecops-security-pipeline.git
cd devsecops-security-pipeline
```

## 6. Python Virtual Environment

```bash
cd sample-app
python3 -m venv venv
source venv/bin/activate
cd ..
```

## 7. Install Dependencies

```bash
source sample-app/venv/bin/activate
pip install --upgrade pip
pip install -r sample-app/requirements.txt
pip install flake8 semgrep
```

## 8. Configure Security Tools

**Trivy:**
```bash
curl -sfL https://raw.githubusercontent.com/aquasecurity/trivy/main/contrib/install.sh | sh -s -- -b /usr/local/bin
trivy --version
```

**Gitleaks:**
```bash
GITLEAKS_VERSION=$(curl -s "https://api.github.com/repos/gitleaks/gitleaks/releases/latest" | grep tag_name | cut -d '"' -f4 | tr -d 'v')
curl -sfL "https://github.com/gitleaks/gitleaks/releases/download/v${GITLEAKS_VERSION}/gitleaks_${GITLEAKS_VERSION}_linux_x64.tar.gz" -o gitleaks.tar.gz
tar -xzf gitleaks.tar.gz gitleaks
sudo mv gitleaks /usr/local/bin/
gitleaks version
```

All tool configs already live in `configs/` (`semgrep.yml`, `trivy.yaml`, `gitleaks.toml`) — no further setup needed.

## 9. Run Locally

```bash
source sample-app/venv/bin/activate
cd sample-app
python app.py
# Visit http://localhost:5000, /health, /info
```

## 10. Run with Docker

```bash
cd sample-app
docker build -t devsecops-sample-app .
docker run -p 5000:5000 devsecops-sample-app
```

## 11. Run with Docker Compose

```bash
docker compose -f docker/docker-compose.yml up --build -d
docker compose -f docker/docker-compose.yml logs -f
```

## 12. Execute Every Script Manually

Run from the project root, in this order:

```bash
bash scripts/lint.sh
bash scripts/sast.sh
bash scripts/secrets.sh
bash scripts/dependency_scan.sh
bash scripts/container_scan.sh
bash scripts/security_gate.sh
bash scripts/deploy.sh          # only after the gate passes
```

Each script writes its report(s) into `reports/`.

## 13. Run GitHub Actions

1. Push the repository to GitHub.
2. The pipeline runs automatically on `push`/`pull_request` to `main` or `develop`.
3. To trigger manually: go to **Actions → DevSecOps Security Pipeline → Run workflow**, optionally overriding `max_high_severity`.

## 14. Read Generated Reports

| File | What it tells you |
|------|--------------------|
| `reports/lint-report.txt` | Style violations |
| `reports/semgrep-report.json` / `.sarif` | SAST findings (SARIF viewable in GitHub Security tab) |
| `reports/secrets-report.json` | Detected secrets, with file + line |
| `reports/dependency-scan-report.json` / `.txt` | Vulnerable dependencies (CVE, severity, fix version) |
| `reports/container-scan-report.json` / `.txt` | Vulnerable OS packages in the built image |
| `reports/security-gate-summary.md` | Final pass/fail decision, per-check |

## 15. Fix Pipeline Failures

- **Lint failure** → run `flake8 sample-app --max-line-length=100` locally and fix reported lines.
- **SAST failure** → open `semgrep-report.json`, find the rule `id` and file/line, refactor the flagged pattern.
- **Secret detected** → remove the secret from code, rotate the exposed credential immediately, then add a legitimate false-positive to the `gitleaks.toml` allowlist if needed.
- **Dependency/container CRITICAL** → check the report for the affected package, bump it in `requirements.txt` (or rebuild image to pick up updated base packages), then re-run the scan.
- **Gate failure with no obvious cause** → re-run `bash scripts/security_gate.sh` locally after regenerating all reports; check `MAX_HIGH_SEVERITY` threshold.

## 16. Push Changes

```bash
git add .
git commit -m "fix: resolve security findings"
git push origin <your-branch>
```

## 17. Verify Successful Pipeline Execution

- Open the **Actions** tab on GitHub and confirm all jobs are green.
- Check the workflow's **Summary** page for the rendered `security-gate-summary.md`.
- Confirm SARIF results appear under **Security → Code scanning alerts**.

## 18. Troubleshooting Common Errors

| Symptom | Likely cause | Fix |
|---------|--------------|-----|
| `permission denied` running a script | Script not executable | `chmod +x scripts/*.sh` |
| `docker: permission denied` | User not in `docker` group | `sudo usermod -aG docker $USER && newgrp docker` |
| Trivy DB download timeout in CI | Rate limiting / network | Re-run job; the workflow caches the DB after first success |
| Gitleaks flags a known-safe string | No allowlist entry | Add a scoped regex/path to `configs/gitleaks.toml` allowlist |
| Health check never passes in `deploy.sh` | App crashed on start | `docker compose logs` to inspect container output |

## 19. Project Maintenance

- Review and bump pinned versions in `sample-app/requirements.txt` monthly.
- Update the base image tag in `sample-app/Dockerfile` (`python:3.12-slim`) periodically to pick up OS security patches.
- Periodically update Semgrep/Trivy/Gitleaks CLI versions used by the workflow and local scripts.
- Re-run `bash scripts/security_gate.sh` after any dependency bump before merging.

## 20. Production Deployment Instructions

1. Ensure the security gate passed on the target commit (check the Actions run).
2. Build and tag a release image:
   ```bash
   docker build -t devsecops-sample-app:$(git rev-parse --short HEAD) sample-app
   ```
3. Push to your container registry (example: GitHub Container Registry):
   ```bash
   docker tag devsecops-sample-app:$(git rev-parse --short HEAD) ghcr.io/<org>/devsecops-sample-app:latest
   docker push ghcr.io/<org>/devsecops-sample-app:latest
   ```
4. On the target host, pull and run via `docker/docker-compose.yml` (update the `image:` field to the registry image if not building locally).
5. Confirm `/health` responds `200` before routing production traffic to the new container.
6. Keep the previous image tag available for immediate rollback if the new deployment misbehaves.
