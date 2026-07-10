<div align="center">
# 💻 Author

Hi, I'm **Deffult**, an Offensive Security Researcher focused on building practical security solutions and researching modern attack surfaces.

My interests include:

* Offensive Security
* Web Application Security
* Red Team Operations
* Active Directory Security
* Malware Analysis
* Reverse Engineering
* Cloud Security
* DevSecOps Automation

I enjoy building security-focused tools, automating defensive workflows, and exploring modern offensive security techniques through hands-on projects and research.

**GitHub:** https://github.com/Deffult

# DevSecOps Security Pipeline

**A production-grade, automated DevSecOps CI/CD pipeline combining SAST, secret detection, dependency scanning, and container security — built with GitHub Actions, Docker, and open-source security tooling.**

![Pipeline](https://img.shields.io/badge/pipeline-passing-brightgreen)
![License](https://img.shields.io/badge/license-MIT-blue)
![Python](https://img.shields.io/badge/python-3.12-3776AB?logo=python&logoColor=white)
![Docker](https://img.shields.io/badge/docker-ready-2496ED?logo=docker&logoColor=white)
![Semgrep](https://img.shields.io/badge/SAST-Semgrep-8250df)
![Trivy](https://img.shields.io/badge/scanner-Trivy-1904DA)
![Gitleaks](https://img.shields.io/badge/secrets-Gitleaks-orange)

</div>

---

##  Overview

**DevSecOps-Security-Pipeline** demonstrates how to bake security directly into a CI/CD pipeline rather than bolting it on afterward ("shift-left security"). Every push and pull request is automatically:

1. Linted for code quality
2. Statically analyzed for vulnerable code patterns (SAST)
3. Scanned for hardcoded secrets
4. Checked for vulnerable dependencies
5. Built into a hardened, non-root Docker image
6. Scanned again at the container level
7. Gated — the pipeline **fails the build** if critical issues are found
8. Reported — SARIF/JSON/Markdown reports are generated and uploaded as artifacts

The included sample application is a minimal Flask API, used purely as a realistic target for the pipeline to scan, build, and deploy.

---

##  Architecture

![Architecture Diagram](assets/architecture.png)

##  Workflow / Pipeline Flow

![Workflow Diagram](assets/workflow.png)

1. **Checkout & Setup** — repository checkout, Python environment, dependency caching
2. **Lint** — Flake8 static code-quality checks
3. **SAST** — Semgrep scans source code for insecure patterns (SARIF + JSON output)
4. **Secret Detection** — Gitleaks scans full git history for leaked credentials
5. **Dependency Scan** — Trivy scans `requirements.txt` for known CVEs
6. **Docker Build** — multi-stage, non-root, slim production image
7. **Container Scan** — Trivy scans the built image + Dockerfile for misconfigurations
8. **Security Gate** — aggregates every stage's findings and enforces pass/fail thresholds
9. **Reports** — all reports uploaded as GitHub Actions artifacts + written to the job summary
10. **Deploy** — (only after the gate passes) Docker Compose deployment with health checks

---

##  Features

-  Fully automated GitHub Actions pipeline (push, PR, and manual dispatch)
-  Static Application Security Testing with **Semgrep** (custom + community rulesets)
-  Secret scanning with **Gitleaks** (full git history, custom allowlist)
-  Dependency & container vulnerability scanning with **Trivy**
-  Configurable **security gate** with severity thresholds
-  SARIF upload to the native **GitHub Security tab**
-  Hardened Docker image: multi-stage build, non-root user, read-only filesystem, dropped capabilities
-  Docker Compose deployment with health checks and resource limits
-  Dependency and Docker layer **caching** for fast CI runs
-  Every script runnable **standalone** for local development, not just in CI

---

##  Folder Structure

```
devsecops-security-pipeline/
├── .github/
│   └── workflows/
│       └── pipeline.yml          # Main GitHub Actions CI/CD pipeline
├── sample-app/
│   ├── app.py                    # Flask API (/, /health, /info)
│   ├── requirements.txt
│   └── Dockerfile                # Hardened, non-root, multi-stage build
├── scripts/
│   ├── lint.sh                   # Flake8 lint
│   ├── sast.sh                   # Semgrep SAST
│   ├── dependency_scan.sh        # Trivy dependency scan
│   ├── secrets.sh                # Gitleaks secret scan
│   ├── container_scan.sh         # Trivy image scan
│   ├── security_gate.sh          # Aggregated pass/fail decision
│   └── deploy.sh                 # Docker Compose deployment
├── configs/
│   ├── semgrep.yml                # Custom Semgrep rules
│   ├── trivy.yaml                 # Trivy scan policy
│   └── gitleaks.toml              # Gitleaks rules + allowlist
├── docker/
│   └── docker-compose.yml         # Hardened local/production compose file
├── reports/                       # Generated scan reports (gitignored contents)
├── assets/                        # Diagrams used in this README
├── README.md
├── LICENSE
└── .gitignore
```

---

##  Installation

### Prerequisites

- Linux (Ubuntu 22.04+ recommended) or WSL2
- Python 3.12+
- Docker & Docker Compose
- Git

### Clone the repository

```bash
git clone https://github.com/<your-username>/devsecops-security-pipeline.git
cd devsecops-security-pipeline
```

---

##  Running Locally

```bash
cd sample-app
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt
python app.py
# App available at http://localhost:5000
```

##  Running with Docker

```bash
cd sample-app
docker build -t devsecops-sample-app .
docker run -p 5000:5000 devsecops-sample-app
```

##  Running with Docker Compose

```bash
docker compose -f docker/docker-compose.yml up --build
```

---

##  GitHub Actions

The pipeline (`.github/workflows/pipeline.yml`) runs automatically on:

- `push` to `main` or `develop`
- `pull_request` targeting `main` or `develop`
- `workflow_dispatch` (manual trigger, with a configurable `max_high_severity` input)

It is composed of 6 jobs: `lint-and-sast`, `secret-scan`, `dependency-scan`, `container-build-and-scan`, `security-gate`, and `pipeline-success`, with the gate job depending on all scan jobs and blocking merges on failure.

---

##  Security Tools

| Tool | Purpose | Output |
|------|---------|--------|
| **Flake8** | Python code-style linting | Text report |
| **Semgrep** | Static Application Security Testing (SAST) | SARIF + JSON |
| **Gitleaks** | Secret / credential detection | JSON |
| **Trivy** | Dependency (fs) + container image scanning | JSON + table |

All thresholds are enforced centrally in `scripts/security_gate.sh`.

---

##  Reports

All scan stages write to the `reports/` directory:

- `lint-report.txt`
- `semgrep-report.json` / `semgrep-report.sarif`
- `secrets-report.json`
- `dependency-scan-report.json` / `.txt`
- `container-scan-report.json` / `.txt`
- `dockerfile-config-report.json`
- `security-gate-summary.md`

In CI, these are uploaded as downloadable **GitHub Actions artifacts** and the gate summary is written directly to the workflow's **Job Summary** page.

---

##  Screenshots

> Add screenshots of your GitHub Actions run, the Security tab SARIF results, and a sample gate summary here once you've run the pipeline in your own repository.

---

##  Future Improvements

- [ ] Add DAST (e.g. OWASP ZAP) against the running container in CI
- [ ] Add SBOM generation (Syft) and attach to release artifacts
- [ ] Add image signing with Cosign / Sigstore
- [ ] Add Slack/Discord notification step on gate failure
- [ ] Add Kubernetes manifests + Kubesec/Kube-bench scanning
- [ ] Add pip-audit as a secondary dependency scanner for cross-validation

---

##  Contributing

Contributions are welcome. Please open an issue to discuss significant changes before submitting a pull request. All PRs must pass the security pipeline before merge.

##  License

Distributed under the MIT License. See [`LICENSE`](LICENSE) for details.

##  Author

Built as an open-source DevSecOps portfolio project.
