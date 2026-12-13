# oficina-infra-db

## Entrega da Fase 3

- [Vídeo atual — 13min29s](https://youtu.be/hgZPRw7hWeA).
- [Documentação e PDF de entrega](https://github.com/15SOAT-JVGG/oficina-infra-k8s/tree/main/docs/fase3).
- [Diagrama de componentes](https://github.com/15SOAT-JVGG/oficina-infra-k8s/blob/main/docs/fase3/ARQUITETURA.md) e [sequências dos fluxos](https://github.com/15SOAT-JVGG/oficina-infra-k8s/blob/main/docs/fase3/SEQUENCIAS.md).
- [Pipeline Terraform/deploy](https://github.com/15SOAT-JVGG/oficina-infra-db/actions/workflows/terraform.yml): Valida Terraform, gera plano em PRs e aplica RDS/rede em homolog ou production pelo fluxo de branches.
- [Swagger da API](https://dcs5hfax0e.execute-api.us-east-1.amazonaws.com/q/swagger-ui/) e [roteiro com todos os pipelines](https://github.com/15SOAT-JVGG/oficina-infra-k8s/blob/main/docs/fase3/ROTEIRO-VIDEO.md).

O runtime depende do Learner Lab ativo; documentos, código e vídeo permanecem disponíveis após o encerramento.


Infraestrutura SQL da **Oficina Mecânica** (FIAP 16SOAT), provisionada com Terraform: PostgreSQLs separados
para OS e Billing. As tabelas DynamoDB do Execution permanecem sob ownership único do repositório `oficina-infra-dynamo`.

## Tecnologias

- Terraform `>= 1.10` e provider AWS `~> 5.80`
- Amazon RDS (PostgreSQL 16, `db.t3.micro`, storage `gp3` criptografado)
- Backups automáticos do RDS e criptografia de armazenamento
- State remoto em S3 com lock nativo (`use_lockfile`), sem DynamoDB
- GitHub Actions para validação, plan e apply

## Branches e ambientes

| Branch | Função | Ambiente / state |
|---|---|---|
| `main` | Integração. Protegida: merge somente via Pull Request. Em PR, roda `fmt`, `validate` e `plan` dos dois ambientes. | — |
| `homolog` | Deploy automático em homologação (`terraform apply`). | `envs/homolog.tfvars` → `oficina-infra-db/homolog/terraform.tfstate` |
| `production` | Deploy automático em produção (`terraform apply`). | `envs/production.tfvars` → `oficina-infra-db/production/terraform.tfstate` |

Fluxo: feature branch → PR para `main` (plan) → merge → PR `main` → `homolog` (apply em homologação) →
PR `homolog` → `production` (apply em produção).

## Recursos criados

| Recurso | Descrição |
|---|---|
| `aws_security_group` + regra de ingress | Security groups separados para OS e Billing; ambos aceitam 5432 do CIDR da VPC padrão. |
| `aws_db_subnet_group` | Subnets da VPC padrão disponíveis no ambiente. |
| `aws_db_instance.database` | PostgreSQL 16 de OS, privado (`publicly_accessible = false`), endereço Terraform preservado para manter o state legado. |
| `aws_db_instance.billing` | PostgreSQL 16 separado e privado para Billing, com database e usuário próprios. |
| `aws_db_instance.sonarqube` | PostgreSQL 16 separado, privado e exclusivo do SonarQube, com backup automático, armazenamento criptografado e proteção contra exclusão. |
| State `oficina-infra-dynamo/<ambiente>` | Ownership separado das tabelas DynamoDB de Execution, evitando declarar os mesmos recursos em dois states. |

### Ownership e limites de isolamento

O repositório `oficina-infra-db` é o único dono dos dois RDS. O repositório `oficina-infra-dynamo` permanece o
único dono das tabelas DynamoDB do Execution e do state `oficina-infra-dynamo/<ambiente>/terraform.tfstate`.
Os repositórios de aplicação consomem outputs e não devem declarar esses mesmos recursos. O endereço Terraform
existente `aws_db_instance.database` continua sendo o banco de OS para evitar recriação/migração de state.

Os PostgreSQL são instâncias distintas e, portanto, têm endpoints, usuários administradores e security groups
separados. Escolhi instâncias separadas em vez de databases no mesmo servidor para manter uma fronteira de falha e
de conectividade por serviço. Isso acrescenta uma instância `db.t3.micro` por ambiente e precisa caber nas cotas e
no custo do Learner Lab antes do apply. Para compatibilidade com os environments existentes, `billing_db_password` pode temporariamente usar
`DB_PASSWORD` como fallback. Antes de aplicar a nova instância, configure uma secret `BILLING_DB_PASSWORD`
independente nos GitHub Environments `homolog` e `production`; o pipeline atual aceita `TF_VAR_billing_db_password`
quando essa secret estiver disponível. As credenciais são segredos operacionais e nunca são outputs.

O isolamento de rede ainda permite conexões de qualquer workload na VPC padrão. Esta configuração não implementa
identidades IAM independentes por serviço: os pods hoje usam a identidade AWS existente do cluster e o Learner Lab
precisa ser validado para IAM Roles for Service Accounts/Pod Identity e policies por tabela (issues
[`oficina-infra-k8s#51`](https://github.com/15SOAT-JVGG/oficina-infra-k8s/issues/51) e
[`oficina-infra-k8s#55`](https://github.com/15SOAT-JVGG/oficina-infra-k8s/issues/55)). Assim, os recursos aqui
criados não provam ainda que um workload OS/Billing não consiga chamar DynamoDB ou que um serviço não alcance o
endpoint do outro Postgres. Não marque o critério de isolamento IAM como atendido até haver roles próprias e testes
negativos no ambiente.

O backup automático do RDS usa a retenção do ambiente (`1` dia por padrão, `7` em produção). Restore ainda precisa
ser ensaiado, assim como seed de massa sintética para reconstrução do ambiente; não existe evidência de restore/seed
nesta mudança. O desenho de PK/GSI/TTL, PITR das tabelas e respectivas permissões ficam no repositório
`oficina-infra-dynamo`, onde o state atual já possui a tabela de estoque.

A instância do SonarQube usa database e usuário próprios, não compartilha dados nem senha com os serviços de negócio,
é privada na VPC e mantém backup automático de um dia no ambiente de homologação. Seu acesso continua limitado pela
rede privada da VPC; políticas de security group por workload ficam pendentes das limitações de identidade do Lab.
Configure a secret `SONAR_DB_PASSWORD` no Environment `homolog` dos repositórios `oficina-infra-db` e
`oficina-infra-k8s` antes do plan/apply. Para produção, configure uma senha própria em `SONAR_DB_PASSWORD`
nos Environments de produção dos dois repositórios.

### Pendências da issue #9

- Configurar uma role IAM exclusiva para Execution, policies limitadas às quatro tabelas e roles independentes para
  OS/Billing; validar que o Learner Lab e a configuração de workload identity do EKS permitem isso. Depois, rodar
  testes negativos de acesso entre serviços.
- Substituir as regras de ingresso por CIDRs/security groups dos workloads específicos, depois de confirmar a
  topologia e os security groups atuais do EKS e Lambda.
- Ligar os deploys do serviço Billing aos outputs `billing_db_*` e manter os deploys do Execution consumindo as
  tabelas gerenciadas por `oficina-infra-dynamo`; configurar `BILLING_DB_PASSWORD` independente nos environments.
- Criar e executar seed sintético por serviço, testar concorrência/deduplicação em AWS e ensaiar restore de RDS e
  DynamoDB com evidência registrada.
- Definir retenção de inbox/outbox e desenhar a consulta pendente da outbox em volume antes de habilitar TTL ou GSI.
- Rodar o plano Terraform com credentials/state reais e conferir que ele preserva o RDS existente antes de qualquer
  apply.

Limites do AWS Academy / Learner Lab: VPC padrão compartilhada com EKS e Lambda, sem roles IAM próprias comprovadas,
Multi-AZ desabilitado por custo e cotas do Lab. O plano da nova instância Billing e as permissões de DynamoDB/PITR
precisam ser confirmados no Learner Lab antes de aplicar.

```mermaid
flowchart LR
    subgraph VPC["VPC padrão (us-east-1)"]
        EKS["EKS<br/>OS"] -->|5432| OS[("RDS PostgreSQL OS")]
        EKS -->|5432| BILLING[("RDS PostgreSQL Billing")]
        LAMBDA["Lambda auth"] -->|5432 legado| OS
    end
    GH["GitHub Actions"] -->|terraform apply| OS
    GH -->|terraform apply| BILLING
    GH -->|state + lock| S3[("S3 backend")]
```

## Variáveis

| Variável | Padrão | Descrição |
|---|---|---|
| `environment` | — | `homolog` ou `production` (definida em `envs/*.tfvars`). |
| `db_password` | — | **Sensível.** Vem de `TF_VAR_db_password`; nunca versionada. |
| `sonar_db_password` | — | **Sensível.** Secret exclusivo para o PostgreSQL do SonarQube. |
| `db_name` / `db_username` | `oficina` / `oficina_admin` | Database e usuário administrador de OS (nomes legados mantidos). |
| `billing_db_name` / `billing_db_username` | `oficina_billing` / `billing_admin` | Database e usuário administrador de Billing. |
| `billing_db_password` | `null` | **Sensível.** Use uma secret independente `BILLING_DB_PASSWORD` nos Environments; fallback temporário é `DB_PASSWORD`. |
| `db_instance_class` | `db.t3.micro` | Classe da instância. |
| `backup_retention_period` | `1` (`7` em produção) | Dias de retenção de backup. |

Outputs de OS legados permanecem (`db_endpoint`, `db_address`, `db_port`, `db_name`, `db_username`, URLs e SG).
Novos outputs explícitos neste state: `os_db_*`, `billing_db_*` e `sonarqube_db_*`. Os nomes das tabelas (`execution_table_names`)
saem do state separado `oficina-infra-dynamo`. Os outputs mostram nomes e endereços, nunca senhas. Atualize os deploys
das aplicações para consumir os outputs corretos antes de habilitar os serviços no ambiente.

Após o apply em homolog ou production, o workflow publica o contrato não sensível do Billing em
`s3://$TF_STATE_BUCKET/oficina/config/v1/<ambiente>/billing-database.json` (versão, ambiente, host, porta,
database e username). O contrato não contém senha. O workflow de deploy do Billing lê esse objeto e injeta os
valores no Pod; mantenha `BILLING_DB_PASSWORD` igual nos GitHub Environments deste repositório e de
`oficina-billing`. O deploy precisa de `s3:GetObject` nesse caminho e falha antes de aplicar manifests se o contrato
estiver ausente ou pertencer a outro ambiente.

## Pré-requisitos (uma vez)

1. Criar manualmente um bucket S3 (nome único) para o state, com versionamento habilitado.
2. Criar os GitHub Environments `homolog` e `production` e configurar em cada um:
   - **Secrets**: `DB_PASSWORD`, `SONAR_DB_PASSWORD` nos Environments `homolog` (já configurada em `oficina-infra-db` e `oficina-infra-k8s`) e `production`, e `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` em `production`. Homolog usa os secrets Organization `HOMOLOG_AWS_ACCESS_KEY_ID`, `HOMOLOG_AWS_SECRET_ACCESS_KEY` e `HOMOLOG_AWS_SESSION_TOKEN`, restritos aos repositórios autorizados; expiram em ~4h.
   - **Variables**: `AWS_REGION` e `TF_STATE_BUCKET` já existem como variables da Organization. Variables de Environment com o mesmo nome têm precedência.
   - Configure as regras de aprovação do Environment conforme a política de promoção do time.

## Execução local

```shell
export AWS_ACCESS_KEY_ID=... AWS_SECRET_ACCESS_KEY=... AWS_SESSION_TOKEN=...
export TF_VAR_db_password='<senha>'

terraform init \
  -backend-config="bucket=<bucket>" \
  -backend-config="key=oficina-infra-db/homolog/terraform.tfstate" \
  -backend-config="region=us-east-1"
terraform plan -var-file=envs/homolog.tfvars
```

Para alternar de ambiente, rode `terraform init -reconfigure` com a `key` correspondente.

## Pipeline

`.github/workflows/terraform.yml`:

- **Pull Request**: `terraform fmt -check` e `validate` sem credenciais para todos os PRs. PRs de branches do mesmo repositório, abertos por `OWNER`, `MEMBER` ou `COLLABORATOR`, também executam `plan` para homolog e production, cada um com o Environment e state correspondentes; PRs de forks e autores sem associação confiável não recebem acesso AWS.
- **Push em `homolog`**: `terraform apply` com `envs/homolog.tfvars`.
- **Push em `production`**: `terraform apply` com `envs/production.tfvars`.
- **Execução manual**: `workflow_dispatch` reaplica o ambiente selecionado quando o workflow é iniciado na branch de mesmo nome, útil após renovar as credenciais temporárias do Learner Lab.

Se o lab for reiniciado, renove os secrets `HOMOLOG_AWS_*` da Organization e os `AWS_*` do Environment `production` antes de rodar as pipelines.

## Documentação relacionada

Swagger/Postman e demais diagramas ficam no repositório da aplicação (`oficina-app`).
