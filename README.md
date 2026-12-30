# aws-platform

AWS の組織・アカウントの共通基盤（ガードレール、共通ワークフロー、運用手順）。CloudFormation で管理する。

個人開発のアプリ（例: snoozers/lazy-home）を、AI に任せて安全に開発するための土台。AI は sandbox アカウントで自由に試し、本番を変えるのは人だけにする。

## 役割

- **置くもの**: アプリに依らない、組織・アカウント単位の設定（OU、SCP・RCP、サインインの権限、証跡、予算、凍結の仕組み、OIDC プロバイダなど）と、その運用手順。
- **置かないもの**: アプリ固有のもの（アプリの Lambda や API、アプリのデプロイ用ロール、アプリの秘密など）。それぞれのアプリのリポジトリに置く。
- 扱いが曖昧なものは、どちらに置くかを決める前に、リポジトリの持ち主に確認する。
- アプリ側のリポジトリからは、このリポジトリのリソースを「アカウントにあるもの」として前提にしてよい。名前などを変えるときは、参照しているアプリへの影響を確かめる。

## アカウント

| アカウント | 役割 | AI の権限 |
|---|---|---|
| 管理 | 組織、サインイン、SCP・RCP、証跡、予算、凍結 | なし |
| sandbox | 開発と検証。実データと本物の秘密は置かない | 管理者相当（上限は SCP） |
| 本番 | アプリ | 閲覧だけ |

## スタック

| スタック | テンプレート | 置く場所 | 中身 |
|---|---|---|---|
| `aws-platform-org-trail` | `templates/org/trail.yaml` | 管理 | 組織の証跡と、記録を置く S3 バケット |
| `aws-platform-org-structure` | `templates/org/structure.yaml` | 管理 | OU |
| `aws-platform-org-accounts` | `templates/org/accounts.yaml` | 管理 | メンバーアカウント（インポート） |
| `aws-platform-org-identity` | `templates/org/identity.yaml` | 管理 | Identity Center の許可セットと割り当て |
| `aws-platform-org-policies` | `templates/org/policies.yaml` | 管理 | sandbox の SCP・RCP、凍結用の SCP |
| `aws-platform-org-freeze` | `templates/org/freeze.yaml` | 管理 | 凍結の Step Functions、通知 |
| `aws-platform-org-freeze-forwarder` | `templates/org/freeze-forwarder.yaml` | 管理（バージニア北部） | 凍結の合図の転送 |
| `aws-platform-org-budget` | `templates/org/budget.yaml` | 管理 | sandbox の予算と、超えたときの凍結 |
| `aws-platform-account-shared` | `templates/account/shared.yaml` | sandbox・本番 | GitHub の OIDC プロバイダ、Access Analyzer、`cfn-planner` |
| `aws-platform-sandbox-ci-roles` | `templates/sandbox/ci-roles.yaml` | sandbox | 検証用・掃除用のロール |
| `aws-platform-sandbox-guard` | `templates/sandbox/guard.yaml` | sandbox | 急増のアラーム、停止役のロール |
| `account-baseline-cloudtrail` | `templates/cloudtrail.yaml` | 本番 | 本番の CloudTrail の証跡（名前をそろえない理由は [docs/deploy.md](docs/deploy.md) の 1） |

- スタック名は `aws-platform-<場所>-<用途>`。リージョンとタグの決まりは [docs/deploy.md](docs/deploy.md) の「共通の決まり」。
- `org-guard-*`、`aws-platform-*`（スタック名）、`cfn-planner`、`github-actions-*`、`OrganizationAccountAccessRole` と許可セットの名前は、SCP の条件に使っている。変えるときは `templates/org/policies.yaml` も直す。

## 文書

| したいこと | 文書 |
|---|---|
| アカウントの準備、ガードレールのデプロイ、拒否テスト、凍結の訓練と復旧 | [docs/runbooks/](docs/runbooks/README.md) |
| デプロイの決まりを知る、本番の CloudTrail を変える | [docs/deploy.md](docs/deploy.md) |
| sandbox にアプリの環境を並列に建てる（アプリが守る決まり） | [docs/sandbox-environments.md](docs/sandbox-environments.md) |
| デプロイ用のロールの権限を決める | [docs/cloudformation-permissions.md](docs/cloudformation-permissions.md) |
| PR を承認するときの注意、月に 1 回の点検 | [段階 1 の手順書](docs/runbooks/stage1-accounts.md)の「このあと、ずっと行うこと」 |

## 運用

- **変更の流れ**: ブランチを切って PR を作る → CI が通る → 持ち主が承認してマージコミットでマージ → 人が手順書のとおりデプロイ。マージしただけでは AWS に反映されない（GitHub Actions からはデプロイしない）。
- **lint**: `make lint`（docker で cfn-lint と checkov を動かす。手元に何も入れなくてよい）。checkov の指摘を受け入れるときは、`.checkov.yaml` に理由を書いて除外する。
- **秘密の検査**: `make secrets`（gitleaks。全履歴を見る）。CI でも動く。
- **SCP・RCP の変更**: Access Analyzer の `validate-policy` に通してから置き、[拒否テスト](docs/runbooks/stage2-2-deny-tests.md)と[凍結の訓練](docs/runbooks/stage2-3-freeze-drill.md)をやり直す。
- **ツールの版**: cfn-lint・checkov・gitleaks は `Makefile`、actions/checkout は `.github/workflows/ci.yml` の SHA。3 か月に 1 回ほど上げる。
