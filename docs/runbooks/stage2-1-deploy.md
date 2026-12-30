# 段階 2-1: ガードレールを置く

組織の証跡・SCP・RCP・予算・凍結の仕組みを管理アカウントに、共通の部品と見張りを sandbox に置く。**本番のアカウントには触らない。** AI（`ai-agent`）には、まだ sandbox の権限を渡さない。

- **始める条件**: [段階 1](stage1-accounts.md) の終わりの条件がすべてそろっている。使うテンプレートが既定ブランチに入っている。
- **使う端末**: 人用のプロファイル（PC）と `owner`。操作はコンソールの CloudShell で行う。
- **費用**: S3 の保管料とアラームで、月 1 USD 前後の見込み。API のアラーム 4 つは、sandbox にある API 1 つにつき、それぞれ月 0.10 USD かかる。

## 置くものと順番

| 順 | スタック | テンプレート | 置く場所 |
|---|---|---|---|
| 1 | `aws-platform-org-trail` | `org/trail.yaml` | 管理・東京 |
| 2 | `aws-platform-org-structure` | `org/structure.yaml` | 管理・東京 |
| 3 | `aws-platform-org-accounts` | `org/accounts.yaml` | 管理・東京（インポート） |
| 4 | `aws-platform-org-identity` | `org/identity.yaml` | 管理・東京 |
| 5 | `aws-platform-org-policies` | `org/policies.yaml` | 管理・東京 |
| 6 | `aws-platform-org-freeze` | `org/freeze.yaml` | 管理・東京 |
| 7 | `aws-platform-org-freeze-forwarder` | `org/freeze-forwarder.yaml` | 管理・**バージニア北部** |
| 8 | `aws-platform-account-shared` | `account/shared.yaml` | sandbox・東京 |
| 9 | `aws-platform-sandbox-ci-roles` | `sandbox/ci-roles.yaml` | sandbox・東京 |
| 10 | `aws-platform-sandbox-guard` | `sandbox/guard.yaml` | sandbox・東京 |
| 11 | `aws-platform-org-budget` | `org/budget.yaml` | 管理・東京 |

## 0. CloudShell の準備

管理アカウントでも sandbox でも、**CloudShell を開くたびに**これを貼る。

1. ポータルから入り、リージョンを東京にして、CloudShell を開く（iPhone でも開けるが、文字入力が多いので PC を勧める）。
2. テンプレートを取ってくる。`<SHA>` は、GitHub で中身を見た既定ブランチのコミットの SHA。
   ```bash
   cd ~ && rm -rf aws-platform && git clone -q https://github.com/snoozers/aws-platform.git && cd aws-platform && git checkout -q <SHA> && git log -1 --oneline
   ```
3. 変更セットを作る `plan` と、実行する `run` を用意する。
   ```bash
   export AWS_REGION=ap-northeast-1 AWS_PAGER=""
   # plan <スタック名> <テンプレート> [名前=値 ...]  変更セットを作り、中身を表示する（まだ何も変わらない）
   plan() {
     STACK=$1; local tpl=$2; shift 2
     CS=""
     aws cloudformation deploy --stack-name "$STACK" --template-file "templates/$tpl" \
       --no-execute-changeset --capabilities CAPABILITY_NAMED_IAM --tags project=aws-platform \
       ${1:+--parameter-overrides "$@"} || return 1
     CS=$(aws cloudformation list-change-sets --stack-name "$STACK" \
       --query 'sort_by(Summaries,&CreationTime)[-1].ChangeSetId' --output text)
     aws cloudformation describe-change-set --change-set-name "$CS" \
       --query 'Changes[].ResourceChange.[Action,LogicalResourceId,ResourceType,Replacement]' --output table
   }
   # run  直前の plan を実行し、終わるまで待つ
   run() {
     [ -n "$CS" ] || { echo "先に plan を打つ"; return 1; }
     aws cloudformation execute-change-set --change-set-name "$CS" || return 1; CS=""; sleep 10
     local s; while s=$(aws cloudformation describe-stacks --stack-name "$STACK" --query 'Stacks[0].StackStatus' --output text); do
       echo "$s"; case $s in *_IN_PROGRESS) sleep 10;; *) break;; esac; done
   }
   ```

4. **管理アカウントのときだけ**、あとで使う値を取る。まだ作っていないスタックの分は空かエラーになるが、そのままでよい。
   ```bash
   SANDBOX_ID=<sandbox のアカウント ID>
   out() { aws cloudformation describe-stacks --stack-name "$1" --query 'Stacks[0].Outputs[0].OutputValue' --output text; }
   ORG_ID=$(aws organizations describe-organization --query Organization.Id --output text)
   ROOT_ID=$(aws organizations list-roots --query 'Roots[0].Id' --output text)
   OU_ID=$(out aws-platform-org-structure); QUARANTINE_ID=$(out aws-platform-org-policies)
   echo "org=$ORG_ID root=$ROOT_ID sandbox=$SANDBOX_ID ou=$OU_ID quarantine=$QUARANTINE_ID"
   ```

**確かめる**: `aws sts get-caller-identity` のアカウント ID が、これから作業するアカウントのもの。`git log` の SHA が、見たコミットと同じ。

`OwnerAdmin` は 1 時間で切れ、CloudShell も 20〜30 分さわらないと終わる。切れたら入り直し、この「0.」を最初からやり直す。

### plan と run の使い方

1. `plan` を打ち、表を読む。書いてあるとおりなら `run` を打つ。
2. `run` の最後が `CREATE_COMPLETE`（更新なら `UPDATE_COMPLETE`）なら成功。
3. それ以外なら、進まずに次で原因を見る。
   ```bash
   aws cloudformation describe-stack-events --stack-name "$STACK" --query 'StackEvents[?contains(ResourceStatus,`FAILED`)].[LogicalResourceId,ResourceStatusReason]' --output table
   ```

最初の作成に失敗したスタックは `ROLLBACK_COMPLETE` になる。原因を直し、スタックを消す。

```bash
aws cloudformation delete-stack --stack-name "$STACK" && aws cloudformation wait stack-delete-complete --stack-name "$STACK"
```

`aws-platform-org-freeze-forwarder` はバージニア北部にある。このスタックのときは、先に `export AWS_REGION=us-east-1` を打ってから、原因を見るコマンドと消すコマンドを打つ。終わったら `export AWS_REGION=ap-northeast-1` で戻す。

次のものは `Retain` なので、スタックを消しても残ることがある。残っていると「すでにある」で失敗するので、消してから、もう一度 `plan` を打つ。

| スタック | 残りうるもの | 消す前に確かめること |
|---|---|---|
| `aws-platform-org-trail` | 証跡のバケット | 中身が空 |
| `aws-platform-org-structure` | OU `Sandbox` | 中にアカウントがない |
| `aws-platform-org-policies` | SCP `org-quarantine` | どこにも付いていない |
| `aws-platform-account-shared` | GitHub の OIDC プロバイダ | sandbox のアカウントである |

---

## 1. 組織の設定（管理アカウント）

### 1-1. CloudTrail を組織で使えるようにし、証跡を置く

いちばん先に置く。このあとの操作がすべて記録に残り、凍結の合図もこの証跡が出す。

```bash
aws organizations enable-aws-service-access --service-principal cloudtrail.amazonaws.com
aws cloudtrail describe-trails --query 'trailList[].Name'      # [] のはず
plan aws-platform-org-trail org/trail.yaml OrganizationId=$ORG_ID
```
`Add` が 3 行なら `run`。

**確かめる**（最初の記録が届くまで 15 分ほど）
```bash
aws cloudtrail get-trail-status --name aws-platform-org-trail --query '[IsLogging,LatestDeliveryTime,LatestDeliveryError]'
aws cloudtrail describe-trails --query 'trailList[].[Name,IsOrganizationTrail,IsMultiRegionTrail]' --output text
aws s3 ls "s3://aws-platform-org-trail-$(aws sts get-caller-identity --query Account --output text)/AWSLogs/$ORG_ID/"
```
- [ ] `IsLogging` が `true`、エラーが空。`True True` と出る。
- [ ] バケットに、管理アカウントと sandbox の両方の ID のフォルダができる。

### 1-2. SCP と RCP を使えるようにする

```bash
aws organizations list-roots --query 'Roots[0].PolicyTypes'
aws organizations enable-policy-type --root-id "$ROOT_ID" --policy-type RESOURCE_CONTROL_POLICY
aws organizations enable-policy-type --root-id "$ROOT_ID" --policy-type SERVICE_CONTROL_POLICY   # すでに有効ならエラーになるが、そのままでよい
```

**確かめる**: もう一度 `list-roots` を打つと、両方が `ENABLED`。

### 1-3. OU を作り、sandbox を移す

```bash
plan aws-platform-org-structure org/structure.yaml OrganizationRootId=$ROOT_ID
```
`Add` が 1 行なら `run`。終わったら sandbox を移す。
```bash
OU_ID=$(out aws-platform-org-structure); echo "$OU_ID"
aws organizations move-account --account-id "$SANDBOX_ID" --source-parent-id "$ROOT_ID" --destination-parent-id "$OU_ID"
```

**確かめる**: `aws organizations list-accounts-for-parent --parent-id "$OU_ID" --query 'Accounts[].Name'` に sandbox が出る。

### 1-4. sandbox アカウントをスタックに取り込む

インポートは、いまあるアカウントを CloudFormation の管理に入れるだけで、アカウント自体は変わらない。出力（`Outputs`）とタグはインポートと同時に付けられないので、`Outputs` を除いた写しで取り込み、そのあと元のテンプレートで足す。

```bash
read -r NAME < <(aws organizations describe-account --account-id "$SANDBOX_ID" --query Account.Name --output text)
read -r MAIL < <(aws organizations describe-account --account-id "$SANDBOX_ID" --query Account.Email --output text)
sed '/^Outputs:/,$d' templates/org/accounts.yaml > ~/accounts-import.yaml
STACK=aws-platform-org-accounts; CS=import-$(date +%Y%m%d%H%M)
aws cloudformation create-change-set --stack-name $STACK --change-set-name $CS --change-set-type IMPORT \
  --template-body file://$HOME/accounts-import.yaml \
  --parameters "ParameterKey=SandboxAccountName,ParameterValue=$NAME" "ParameterKey=SandboxAccountEmail,ParameterValue=$MAIL" \
  --resources-to-import "[{\"ResourceType\":\"AWS::Organizations::Account\",\"LogicalResourceId\":\"SandboxAccount\",\"ResourceIdentifier\":{\"AccountId\":\"$SANDBOX_ID\"}}]"
aws cloudformation wait change-set-create-complete --stack-name $STACK --change-set-name $CS
aws cloudformation describe-change-set --stack-name $STACK --change-set-name $CS --query 'Changes[].ResourceChange.[Action,LogicalResourceId]' --output text
```
`Import  SandboxAccount` の 1 行だけなら実行する。
```bash
aws cloudformation execute-change-set --stack-name $STACK --change-set-name $CS
aws cloudformation wait stack-import-complete --stack-name $STACK
aws cloudformation detect-stack-drift --stack-name $STACK
sleep 30; aws cloudformation describe-stack-resource-drifts --stack-name $STACK --query 'StackResourceDrifts[].[LogicalResourceId,StackResourceDriftStatus]' --output text
```
ドリフトが `IN_SYNC` なのを見てから、出力とタグを足す。名前とメールアドレスは、インポートのときの値が引き継がれる。
```bash
plan aws-platform-org-accounts org/accounts.yaml
aws cloudformation describe-change-set --change-set-name "$CS" --query 'Changes[].ResourceChange.Details[].Target.[Attribute,Name]' --output text
```
`Modify` が `SandboxAccount` の 1 行で、`Replacement` が `False`、変わるのが `Tags` だけなら `run`。`AccountName` や `Email` が出たら実行しない（CloudFormation からは変えられず、更新もロールバックも失敗する）。

**確かめる**
- [ ] `run` の最後が `UPDATE_COMPLETE`。
- [ ] `aws cloudformation list-exports --query 'Exports[].Name'` に `aws-platform-sandbox-account-id` がある。

### 1-5. Identity Center の権限を置く

```bash
INSTANCE_ARN=$(aws sso-admin list-instances --query 'Instances[0].InstanceArn' --output text)
STORE=$(aws sso-admin list-instances --query 'Instances[0].IdentityStoreId' --output text)
uid() { aws identitystore list-users --identity-store-id "$STORE" --query "Users[?UserName=='$1'].UserId" --output text; }
plan aws-platform-org-identity org/identity.yaml InstanceArn=$INSTANCE_ARN OwnerUserId=$(uid owner) AiAgentUserId=$(uid ai-agent) AssignSandboxAi=false
```
`Add` が 6 行（許可セット 4 つと、`owner` の割り当て 2 つ）で、`AiInSandbox` が**ない**ことを見てから `run`。

**確かめる**
- [ ] ポータルに `owner` で入り直すと、管理と sandbox の両方に `OwnerAdmin` が出る。
- [ ] `ai-agent` では、まだ何も見えない。

続けて、段階 1 で作った仮の権限を片付ける。**`OwnerAdmin` で管理アカウントに入り直してから**行う。

1. Identity Center →「AWS アカウント」→ 管理アカウント → `owner` の `AdministratorAccess` の割り当てを外す。
2. 「許可セット」の `AdministratorAccess` を消す。

**確かめる**: ポータルの管理アカウントに `OwnerAdmin` だけが出る。

### 1-6. SCP と RCP を置く

1-5 で入り直しているので、先に「0. CloudShell の準備」を行う。

ポリシーを置く前に、Access Analyzer の検査に**必ず**通す。

```bash
python3 -c 'import yaml' 2>/dev/null || pip3 install -q pyyaml
python3 - <<'PY'
import json, subprocess, yaml
class L(yaml.SafeLoader): pass
L.add_multi_constructor("!", lambda l, s, n: "o-exampleorg1" if s == "Ref" else "repo:example/*")
for name, r in yaml.load(open("templates/org/policies.yaml"), L)["Resources"].items():
    p = r["Properties"]
    out = subprocess.run(["aws", "accessanalyzer", "validate-policy", "--policy-type", p["Type"],
        "--policy-document", json.dumps(p["Content"]), "--output", "json",
        "--query", "findings[].[findingType,issueCode,findingDetails]"], capture_output=True, text=True)
    print(name, out.stdout or out.stderr)
PY
```

**確かめる**
- [ ] 5 つのポリシーの名前（テンプレートの論理 ID）がすべて出て、それぞれの結果が `[…]` の一覧（空なら `[]`）になっている。`An error occurred` などが出たら、検査できていない。
- [ ] `ERROR` と `SECURITY_WARNING` が、次の 2 件のほかにない。あれば、置かずに記録して相談する。`apigateway:TagResource` と `apigateway:UntagResource` が存在しない操作だという `ERROR` は想定内（AWS の一覧に載っていない）。

検査に通ったら置く。

```bash
GH_OWNER_ID=<このリポジトリの sub_claim_prefix（repo:snoozers@数字/…）の、snoozers@ のうしろの数字>
plan aws-platform-org-policies org/policies.yaml OrganizationId=$ORG_ID GitHubOwner=snoozers GitHubOwnerId=$GH_OWNER_ID
```
`Add` が 5 行なら `run`（2 回目以降は、直したポリシーだけが `Modify` で、`Replacement` が `True` でないこと）。ここから sandbox に制限がかかる。

**確かめる**
```bash
for t in SERVICE_CONTROL_POLICY RESOURCE_CONTROL_POLICY; do aws organizations list-policies-for-target --target-id "$OU_ID" --filter $t --query 'Policies[].Name' --output text; done
aws organizations list-targets-for-policy --policy-id "$(aws cloudformation describe-stacks --stack-name aws-platform-org-policies --query 'Stacks[0].Outputs[0].OutputValue' --output text)"
```
- [ ] SCP に `org-sandbox-allowed-services`、`org-sandbox-guardrails`、`org-sandbox-identity`、RCP に `org-sandbox-resources` がある。
- [ ] 凍結用の SCP の対象が**空**（どこにも付いていない）。

### 1-7. 凍結の仕組みを置く

```bash
plan aws-platform-org-freeze org/freeze.yaml OrganizationId=$ORG_ID NotificationEmail=<通知先のメールアドレス>
```
`Add` が 12 行なら `run`。続けて、バージニア北部に転送を置く。
```bash
QUARANTINE_ID=$(out aws-platform-org-policies)
AWS_REGION=us-east-1 plan aws-platform-org-freeze-forwarder org/freeze-forwarder.yaml QuarantinePolicyId=$QUARANTINE_ID
```
`Add` が 2 行なら、同じリージョンを付けて実行する。
```bash
AWS_REGION=us-east-1 run
```
届いたメールの「Confirm subscription」を開く。

**確かめる**
- [ ] 2 つとも `CREATE_COMPLETE`。
- [ ] SNS のトピック `aws-platform-freeze` のサブスクリプションが「確認済み」。

---

## 2. sandbox に置く

ポータルから **sandbox** の `OwnerAdmin` に入り、CloudShell を開いて「0. CloudShell の準備」を行う。`aws sts get-caller-identity` が sandbox の ID であることを見る。

### 2-1. S3 の公開ブロックをアカウント全体にかける

CloudFormation では設定できないので、コマンドで行う。

```bash
ME=$(aws sts get-caller-identity --query Account --output text)
aws s3control put-public-access-block --account-id "$ME" --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
aws s3control get-public-access-block --account-id "$ME"
```

**確かめる**: 4 つとも `true`。

### 2-2. 共通の部品を置く

`sub` は、段階 1 で控えた `sub_claim_prefix` に続けて書く。

```bash
APP_SUB=<アプリのリポジトリの sub_claim_prefix>
PLATFORM_SUB=<このリポジトリの sub_claim_prefix>
plan aws-platform-account-shared account/shared.yaml "PlannerSubjects=$APP_SUB:ref:refs/heads/master"
```
`Add` が 3 行なら `run`。続けて、CI のロールを置く。

検証用ロールは管理者相当の権限を持ち、信頼した PR から使える。使うワークフローができる段階 4 まで誰も使えないように、**どの PR にも当たらない仮の値**（実在しないリポジトリ）で置く。

```bash
plan aws-platform-sandbox-ci-roles sandbox/ci-roles.yaml "VerifySubjects=repo:snoozers/none:pull_request" "CleanerSubject=$PLATFORM_SUB:ref:refs/heads/main"
```
`Add` が 2 行なら `run`。

**確かめる**: IAM の「ID プロバイダ」に `token.actions.githubusercontent.com` が 1 つ、ロールに `cfn-planner`・`github-actions-sandbox-verify`・`github-actions-sandbox-cleaner` がある。

Access Analyzer の検出結果（作ってから 30 分ほどで出そろう）には、`AWSReservedSSO_` で始まるロール、`OrganizationAccountAccessRole`、`org-guard-stopper`（2-3 で作る）が出る。どれも想定内。`org-guard-stopper` のほかは本番の監査にも出るので、段階 3 の前に扱いを決める。

### 2-3. 見張りと停止役を置く

同時実行のしきい値は、段階 1 で控えた Lambda の上限が 10 以上なら、既定（8）のまま。10 より小さければ、その 8 割にする（`ConcurrentExecutionsThreshold=<値>` を `plan` の最後に足す）。

```bash
plan aws-platform-sandbox-guard sandbox/guard.yaml ManagementAccountId=<管理アカウントの ID>
```
`Add` が 10 行なら `run`。

**確かめる**: `aws cloudwatch describe-alarms --alarm-name-prefix org-guard- --query 'MetricAlarms[].[AlarmName,StateValue]' --output text` に 7 つ出て、しばらくすると `OK` になる。

---

## 3. 予算を置く（管理アカウント）

```bash
plan aws-platform-org-budget org/budget.yaml NotificationEmail=<通知先のメールアドレス>
```
`Add` が 4 行なら `run`。

**確かめる**: Billing →「予算」に `aws-platform-sandbox` があり、アクションが 2 つとも「スタンバイ」。

---

## 終わったら

- [ ] 11 個のスタックがすべて `CREATE_COMPLETE`（`aws-platform-org-accounts` は `UPDATE_COMPLETE`）。
- [ ] [拒否テスト](stage2-2-deny-tests.md)と[凍結の訓練](stage2-3-freeze-drill.md)へ進む。両方が終わるまで、AI に sandbox の権限を渡さない。

## 困ったとき

| 起きたこと | すること |
|---|---|
| `plan` で「No changes to deploy」と出る | すでに同じ内容になっている。次へ進む |
| 組織のポリシーの作成が `ConcurrentModificationException` で失敗 | ほかの操作と重なった。少し待って、「0.」の「plan と run の使い方」の、最初の作成に失敗したときの手順でやり直す |
| SCP を置いたら sandbox で owner の操作も拒否された | `OwnerAdmin` で入っているかを見る。急ぐなら管理アカウントで、OU からそのポリシーを外す（「0.」のあとで `aws organizations detach-policy --policy-id <ID> --target-id $OU_ID`）。直したら付け直す |
| sandbox で、CloudFormation が `organizations:` や `sso:` の操作の拒否で失敗した | スキーマに書かれた権限のうち、許可リストにないものをハンドラーが実際に呼んでいる。エラーに出た操作の名前を記録し、`org/policies.yaml` の許可リストに足す PR を作る |
| 出力を参照しているスタックが消せない | 番号の逆の順番に消す |
