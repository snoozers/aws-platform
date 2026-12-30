# aws-platform

AWS の組織・アカウントの共通基盤（ガードレール、共通ワークフロー、運用手順）を CloudFormation で管理するリポジトリ。役割・スタック・運用は `README.md`、デプロイの決まりは `docs/deploy.md`、作業の手順は `docs/runbooks/` が正本。

## 置くもの・置かないもの
- アプリに依らない、組織・アカウント単位の設定・リソースだけを置く。アプリ固有のもの（アプリの関数・API・デプロイ用ロール・秘密など）は置かない。
- どちらに置くか曖昧なものは、テンプレートを書く前にユーザーに確認する。
- アプリのリポジトリ（例: snoozers/lazy-home）のファイルは、このリポジトリの作業では変更しない。参照されている名前を変えるときは、影響をユーザーに伝える。

## 構成
- `templates/org/`（管理アカウント）、`templates/account/`（sandbox と本番の両方）、`templates/sandbox/`（sandbox だけ）。スタック名は `aws-platform-<場所>-<用途>`。リージョンとタグの決まり（例外を含む）は `docs/deploy.md` の「共通の決まり」。
- `templates/cloudtrail.yaml` の `account-baseline-*` という名前は変えない（本番で動いていて、変えると作り直しになる）。
- `org-guard-*`、`aws-platform-*`（スタック名）、`cfn-planner`、`github-actions-*`、`OrganizationAccountAccessRole` と許可セットの名前は、SCP の条件に使っている。変えるときは `templates/org/policies.yaml` も直す。
- sandbox に建てるアプリの環境は、`docs/sandbox-environments.md` の決まりで名前を分ける。自分の環境のほかは変えない・消さない。
- 新しいテンプレートを足したら、`README.md` のスタックの表、デプロイの手順（`docs/runbooks/stage2-1-deploy.md` か `docs/deploy.md`）、`docs/cloudformation-permissions.md` を合わせて直す。
- 新しい種類の AWS リソースを使うときは、CloudFormation のスキーマ（`handlers.permissions`）で必要な権限を確かめ、`docs/cloudformation-permissions.md` に残す。スキーマは cfn-lint に同梱のもの（`cfnlint/data/schemas`）を使う。AWS から取得するときは外部への通信になるので、ユーザーに `!` を付けたコマンドで実行してもらう。

## 開発コマンド
- `make lint`: cfn-lint と checkov（docker）。コミットの前に通す。checkov の指摘を除外するときは `.checkov.yaml` に理由を書く。
- `make secrets`: gitleaks で全履歴の秘密を探す（git worktree の中では動かない）。
- 自前の検査スクリプトは置かない。検査は既製のもの（cfn-lint、checkov、gitleaks、Access Analyzer の validate-policy）を使う。

## 安全ルール
- AWS へのデプロイ、リソースの作成・変更・削除は、毎回ユーザーに確認してから行う。デプロイは人（`owner`）が変更セットを見て実行するので、Claude は手順とコマンドを示す。
- git push、PR の作成、Issue へのコメントも、毎回ユーザーに確認してから行う。
- 変更は PR で入れる（main への直接の push は最初のコミットだけ）。マージはマージコミットで行い、スカッシュとリベースは使わない（コミットを作者ごとそのまま残すため）。
- push と PR の作成は AI 用の GitHub アカウント、承認とマージは `snoozers` が行う（AI 用の GitHub アカウントへの切り替えは `docs/runbooks/stage1-accounts.md` の B-4 から）。
- コミットの作者は、持ち主 `snoozers` の noreply のアドレスにする。作者の設定は変えない。GitHub の API や MCP でファイルを直接コミットしない。
- 秘密情報（`.env`、`~/.aws` の中身、認証情報）は読まない。テンプレートにも書かない。
- リポジトリは public にする。アカウント ID・組織 ID・メールアドレス・通知先・非公開の Issue の番号や URL・まだ対策していない弱点を、ファイルにもコミットメッセージにも PR にも書かない。ID は `${AWS::AccountId}` などの擬似パラメータか、既定値のないパラメータにする。

## タスク管理
- Issue は snoozers/external-brain に起票する（ラベルは `project:aws-account-baseline`）。このリポジトリには Issue を作らない。

## 応答言語
- ユーザーへの回答は日本語で行う。
