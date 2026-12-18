# 01 — Containerized web app on Azure App Service, deployed with Terraform

A static page packaged in my own Docker image, published to GitHub Container Registry, and deployed to Azure App Service with Terraform. The whole environment is created with one `terraform apply` and removed with one `terraform destroy`. Nothing is clicked by hand.

![Live site on Azure App Service](captures/01-site-live-app-service.jpg)

## Architecture

```
Dockerfile ──build──▶ image hybridops-site:1.0 ──push──▶ ghcr.io (public)
                                                            │ pull
Terraform ──apply──▶ Resource group ─▶ App Service plan (Linux, B1) ─▶ Linux Web App
                                                            │
                                     https://app-hybridops01-<suffix>.azurewebsites.net
```

| Layer | What I used |
|---|---|
| Image | `nginx:alpine` + my `index.html` ([docker/](docker/)) |
| Registry | GitHub Container Registry (`ghcr.io/monkamstevekevin/hybridops-site:1.0`) |
| IaC | Terraform, provider `hashicorp/azurerm ~> 5.0` ([terraform/](terraform/)) |
| Cloud | Azure: resource group, App Service plan (Linux, B1), Linux Web App, region `canadacentral` |

## Terraform layout

| File | Content |
|---|---|
| `main.tf` | Provider, resource group, App Service plan, Linux Web App (`site_config.application_stack` points to the GHCR image), `https_only = true` |
| `variables.tf` | `prefix` (`hybridops01`) and `location` (`canadacentral`), with descriptions |
| `outputs.tf` | `webapp_hostname`, the public URL of the app |

Resources reference each other (`azurerm_resource_group.rg.name`, `azurerm_service_plan.service_plan.id`), so Terraform builds the dependency graph itself: it creates the group, then the plan, then the app, and destroys them in reverse order. No `depends_on` is needed.

## How to run it

Prerequisites: Azure CLI logged in (`az login`), Terraform ≥ 1.5.

```bash
cd terraform
export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv)   # kept out of the code
terraform init
terraform plan -out=tfplan      # read the plan before applying
terraform apply "tfplan"        # applies exactly what was reviewed
terraform output webapp_hostname
terraform destroy               # B1 is billed by the hour: remove it after the demo
```

## Security and cost choices

- **No secrets in the repository.** The subscription ID comes from an environment variable. State files, plan files and `.env` are ignored (`*.tfstate`, `*tfplan`, `*.env`). I checked each one with `git check-ignore -v` and ran `git add -n` before every commit.
- **HTTPS only** on the web app.
- **Public image, no registry credentials** needed in Azure.
- **Cost control:** the stack lives only as long as the demo; `terraform destroy` removes all 3 resources.

## Problems I hit, and how I solved them

| Problem | Cause | Fix |
|---|---|---|
| Plan file would have been pushed to GitHub | `.gitignore` did not cover `tfplan` | Found it with `git check-ignore -v tfplan` before committing, then added `*tfplan` |
| Resource named `hybridops01` instead of `rg-hybridops01` | I had confused the Terraform logical name with the `name` attribute | Caught it by reading the plan output; logical name `rg`, `name = "rg-${var.prefix}"` |
| `MissingSubscriptionRegistration` for `Microsoft.Web` | The resource provider was not registered on a new pay-as-you-go subscription | `az provider register --namespace Microsoft.Web` |
| `Current Limit (B1 App Service instances): 0` | New subscriptions start with zero App Service quota | Requested a quota increase for Canada Central in the Azure portal (Quotas › App Service), then re-ran plan and apply |

The last two were platform errors, not code errors. Reading the full error message told me which one it was.

## What's next

- Store the registry token in a credential helper instead of `~/.docker/config.json`
- Remote Terraform state in an Azure Storage account
- A CI pipeline that builds the image and runs `terraform plan` on each pull request
