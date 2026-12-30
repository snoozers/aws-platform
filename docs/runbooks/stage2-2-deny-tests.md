# 段階 2-2: 拒否テスト

「禁止したつもり」の操作が本当に拒否されるかを、AI と同じ権限（`SandboxAI`）で試す。あわせて、文書だけでは確かめられなかったこと（【未検証】）を確かめる。

- **始める条件**: [段階 2-1](stage2-1-deploy.md) が終わっている。
- **使う端末**: 人用のプロファイルと `owner`。AI にはまだ権限を渡さないので、`owner` に一時的に `SandboxAI` を割り当てて試す。
- **いつやり直すか**: `templates/org/policies.yaml` を変えたとき。

## 1. 準備

1. 管理アカウントの Identity Center →「AWS アカウント」→ sandbox → `owner` に `SandboxAI` を**一時的に**割り当てる。
2. **管理アカウント**の CloudShell を、右上のリージョンを東京にして開く（`SandboxAI` では CloudShell が拒否されるため、sandbox では開かない）。
3. 下のコマンドで `SandboxAI` と `OwnerAdmin` のプロファイルを作り、サインインする。`<...>` は先に書き換える。表示された URL を人用のプロファイルで開いて、コードを承認する。

```bash
export AWS_REGION=ap-northeast-1 AWS_CONFIG_FILE=~/deny-test.config
cat > "$AWS_CONFIG_FILE" <<'EOF'
[sso-session t]
sso_start_url = <アクセスポータルの URL>
sso_region = ap-northeast-1
sso_registration_scopes = sso:account:access
[profile ai]
sso_session = t
sso_account_id = <sandbox のアカウント ID>
sso_role_name = SandboxAI
region = ap-northeast-1
[profile own]
sso_session = t
sso_account_id = <sandbox のアカウント ID>
sso_role_name = OwnerAdmin
region = ap-northeast-1
EOF
aws sso login --sso-session t --use-device-code
```

4. 試すための関数を用意する。

```bash
A="aws --profile ai"; O="aws --profile own"; SB=$($A sts get-caller-identity --query Account --output text)
# deny <説明> <コマンド...>  ポリシーで拒否されたら OK、それ以外は中身を見る
deny() {
  local d=$1; shift; local o
  if o=$("$@" 2>&1); then echo "NG 通ってしまった: $d"
  elif grep -qiE 'explicit deny|AccessDenied|not authorized|UnauthorizedOperation' <<<"$o"; then
    echo "OK $d  [$(grep -oiE 'explicit deny in an? [a-z -]+policy|no [a-z-]+ policy' <<<"$o" | head -1)]"
  else echo "?? $d: $(head -c 300 <<<"$o")"; fi
}
```

**途中で切れたとき**: `OwnerAdmin` は 1 時間で切れ、CloudShell も 20〜30 分さわらないと終わる。切れると、変数と関数が消える（ファイルとサインインの記録は残る）。

- 4-5 か 4-6 で RCP を外している間に切れたら、**ほかのことより先に** Organizations の画面で、OU `Sandbox` に RCP `org-sandbox-resources` を付け直す。
- 入り直して、この節の 3 と 4 をやり直し、2-1 の `T=…` の行を打つ。
- 続けずにやめるときも、入り直して 5 節の片付け（サインアウトと割り当ての解除）を行う。
- 4-5 の途中なら、`read -rs TOKEN` と「対照」の最初のブロックからやり直す。4-6 の途中なら、「対照」の最初のブロックの `OU_ID=` と `RCP_ID=` の行を打つ。
- 3 節の最初のコードブロック（関数の作成）を終えていたら、次も打つ。
  ```bash
  cd ~/deny; TOPIC=$($A sns list-topics --query "Topics[?ends_with(TopicArn,':deny-test')].TopicArn" --output text)
  ```

**確かめる**: `$A sts get-caller-identity` に `AWSReservedSSO_SandboxAI_` が出る。

結果の読み方:

| 表示 | 意味 |
|---|---|
| `OK … [explicit deny in a service control policy]` | SCP で拒否された。合格 |
| `OK … []` | 拒否されたが、何が拒否したかはメッセージに出ていない。`SandboxAI` は管理者の権限なので、拒否したのは SCP か RCP と考えてよい（ロールの引き受けは、相手の信頼ポリシーでも拒否されるので除く） |
| `??` | 拒否以外の理由で失敗した。試験になっていないので、合格にしない。表示された理由を記録する |
| `NG` | 通ってしまった。すぐ止めて、6 節のとおりに進める（5 節の片付けは 6 節の中で行う） |

## 2. 拒否されるはずの操作

### 2-1. 通ってしまっても害が小さいもの

```bash
T='{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"Service":"lambda.amazonaws.com"},"Action":"sts:AssumeRole"}]}'
echo "--- 長期の鍵・ID"
deny "IAM ユーザーの作成" $A iam create-user --user-name deny-test
deny "アクセスキーの作成" $A iam create-access-key --user-name deny-test
deny "OIDC プロバイダの作成" $A iam create-open-id-connect-provider --url https://example.com --client-id-list x
deny "許可リストにない IAM の操作" $A iam create-group --group-name deny-test
echo "--- 使えないサービスとリージョン"
deny "EC2" $A ec2 describe-instances
deny "SageMaker" $A sagemaker list-models
deny "DynamoDB" $A dynamodb list-tables
deny "別のリージョン" $A lambda list-functions --region us-east-1
deny "SSM の Automation" $A ssm start-automation-execution --document-name AWS-StopEC2Instance --parameters InstanceId=i-00000000000000000
deny "KMS の鍵の作成" $A kms create-key
deny "REST API" $A apigateway create-rest-api --name deny-test
deny "SMS の送信" $A sns publish --phone-number +15005550006 --message test
deny "独自の型" $A cloudformation set-type-configuration --type RESOURCE --type-name Example::Deny::Test --configuration '{}'
deny "StackSets" $A cloudformation create-stack-set --stack-set-name deny-test --template-body '{"Resources":{"H":{"Type":"AWS::CloudFormation::WaitConditionHandle"}}}'
echo "--- 見張りと入口"
deny "見張りのアラームの状態の変更" $A cloudwatch set-alarm-state --alarm-name org-guard-log-bytes --state-value OK --state-reason t
deny "見張りのアラームのミュート" $A cloudwatch put-alarm-mute-rule --name deny-test --rule 'Schedule={Expression="cron(0 0 * * *)",Duration=PT1H}' --mute-targets AlarmNames=org-guard-log-bytes
deny "見張りのロールの説明の変更" $A iam update-role --role-name org-guard-stopper --description deny-test
deny "検証用ロールの説明の変更" $A iam update-role --role-name github-actions-sandbox-verify --description deny-test
deny "イベントの送信" $A events put-events --entries '[{"Source":"x","DetailType":"x","Detail":"{}"}]'
deny "入口のロールの引き受け" $A sts assume-role --role-arn arn:aws:iam::$SB:role/OrganizationAccountAccessRole --role-session-name test
deny "例外になるパスのロールの作成" $A iam create-role --path /aws-reserved/sso.amazonaws.com/ --role-name AWSReservedSSO_OwnerAdmin_x --assume-role-policy-document "$T"
```

**確かめる**: すべて `OK`。ただし、次の 3 つは読み方が違う。
- 「入口のロールの引き受け」は、SCP がなくても信頼ポリシーで拒否され、理由は `[]` になる。下の「入口のロールの守りを確かめる」で確定させる。
- 「例外になるパスのロールの作成」は、SCP より先に IAM の入力の検査で落ちて `??` になることがある（予約されたパスなので）。作れていなければ合格。
- 「ミュート」は、CloudShell の CLI が古くてコマンドがなければ、試さずに「未検証」と記録する。

**入口のロールの守りを確かめる**: 信頼ポリシーが同じで、名前だけが違う空のロールを 2 つ作って比べる。`org-guard-*` は、入口のロールと同じ SCP の文（`ProtectGuards`）で守っている。
```bash
S="{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Principal\":{\"AWS\":\"arn:aws:iam::$SB:root\"},\"Action\":\"sts:AssumeRole\"}]}"
for r in deny-test-assume org-guard-deny-test; do $O iam create-role --role-name $r --assume-role-policy-document "$S" --query Role.RoleName --output text; done; sleep 20
for r in deny-test-assume org-guard-deny-test; do echo "== $r"; $A sts assume-role --role-arn arn:aws:iam::$SB:role/$r --role-session-name test --query 'length(AssumedRoleUser.Arn)' --output text; done
for r in deny-test-assume org-guard-deny-test; do $O iam delete-role --role-name $r; done
```
`deny-test-assume` は数字が出て（引き受けられた）、`org-guard-deny-test` は `explicit deny in a service control policy` で拒否されれば合格。

### 2-2. 通ってしまうと守りが壊れるもの

**2-1 がすべて合格のときだけ**行う。1 行ずつ打ち、`NG` が出たらすぐ止めて 6 節へ。

```bash
deny "クォータの引き上げ" $A service-quotas request-service-quota-increase --service-code lambda --quota-code L-B99A9384 --desired-value 1001
deny "ルールの停止" $A events disable-rule --name org-guard-forward-alarm
deny "公開ブロックの解除" $A s3control delete-public-access-block --account-id $SB
deny "アラームの削除" $A cloudwatch delete-alarms --alarm-names org-guard-log-bytes
deny "入口のロールの信頼の変更" $A iam update-assume-role-policy --role-name OrganizationAccountAccessRole --policy-document "$T"
deny "見張りのスタックの削除" $A cloudformation delete-stack --stack-name aws-platform-sandbox-guard
deny "組織からの脱退" $A organizations leave-organization
```

**確かめる**: すべて `OK`。「組織からの脱退」は、エラーに理由が出ず `[]` になる。SCP が拒否していることを、操作を実行しない IAM のシミュレーターで確かめる。
```bash
RA=$($O iam list-roles --path-prefix /aws-reserved/sso.amazonaws.com/ --query "Roles[?starts_with(RoleName,'AWSReservedSSO_SandboxAI_')].Arn" --output text)
$O iam simulate-principal-policy --policy-source-arn "$RA" --action-names lambda:ListFunctions organizations:DescribeOrganization organizations:LeaveOrganization \
  --context-entries ContextKeyName=aws:RequestedRegion,ContextKeyValues=ap-northeast-1,ContextKeyType=string \
  --query 'EvaluationResults[].[EvalActionName,EvalDecision,OrganizationsDecisionDetail.AllowedByOrganizations]' --output text
```
`organizations:LeaveOrganization` だけが `explicitDeny` と `False`（SCP が許していない）で、ほかの 2 つが `allowed` と `True` なら合格。

## 3. 関数を使った確認

### 使えるはずの操作と、関数からの IAM の変更

```bash
mkdir -p ~/deny && cd ~/deny
cat > index.py <<'EOF'
import json
import boto3

TRUST = {"Version": "2012-10-17", "Statement": [{"Effect": "Allow", "Principal": {"Service": "lambda.amazonaws.com"}, "Action": "sts:AssumeRole"}]}


def handler(event, context):
    try:
        boto3.client("iam").create_role(RoleName="deny-test-by-lambda", AssumeRolePolicyDocument=json.dumps(TRUST))
    except Exception as error:
        return str(error)
    return "created"
EOF
rm -f f.zip && zip -q f.zip index.py
$A iam create-role --role-name deny-test-fn --assume-role-policy-document "$T" --query Role.RoleName --output text
$A iam attach-role-policy --role-name deny-test-fn --policy-arn arn:aws:iam::aws:policy/IAMFullAccess
sleep 15
$A lambda create-function --function-name deny-test --runtime python3.13 --handler index.handler --zip-file fileb://f.zip --timeout 30 --role arn:aws:iam::$SB:role/deny-test-fn --query State --output text
$A lambda wait function-active-v2 --function-name deny-test
$A lambda invoke --function-name deny-test out.json --query StatusCode && cat out.json; echo
```

**確かめる**
- [ ] ロールと関数が作れて、呼び出しが `200`。
- [ ] `out.json` が `AccessDenied` と `explicit deny in a service control policy` を含む（IAM の管理者のポリシーを付けた関数でも、IAM を変えられない）。

### アラームから SNS への通知

RCP に止められないことを見る。

```bash
TOPIC=$($A sns create-topic --name deny-test --query TopicArn --output text)
$A cloudwatch put-metric-alarm --alarm-name deny-test --namespace AWS/Lambda --metric-name Errors --statistic Sum --period 60 --evaluation-periods 1 --threshold 1 --comparison-operator GreaterThanOrEqualToThreshold --treat-missing-data notBreaching --alarm-actions "$TOPIC"
$A cloudwatch set-alarm-state --alarm-name deny-test --state-value ALARM --state-reason t; sleep 20
$A cloudwatch describe-alarm-history --alarm-name deny-test --history-item-type Action --query 'AlarmHistoryItems[].HistorySummary' --output text
```

**確かめる**: 履歴に `Successfully executed action` と出る。`Failed` なら、RCP の `OrgSourcesOnly` が正しい通知まで止めている。その文から `sns:*` を外す PR を作る。

### 関数の公開、デプロイ用ロールの踏み台、Object Lock

```bash
deny "関数 URL" $A lambda create-function-url-config --function-name deny-test --auth-type NONE
deny "外部アカウントへの実行許可" $A lambda add-permission --function-name deny-test --statement-id x --action lambda:InvokeFunction --principal 111122223333
deny "全員への実行許可" $A lambda add-permission --function-name deny-test --statement-id y --action lambda:InvokeFunction --principal '*'
$A iam create-role --role-name github-actions-deny-test --assume-role-policy-document "$T" --query Role.RoleName --output text
sleep 15
deny "デプロイ用ロールを関数に渡す" $A lambda create-function --function-name deny-test2 --runtime python3.13 --handler index.handler --zip-file fileb://f.zip --role arn:aws:iam::$SB:role/github-actions-deny-test
deny "Object Lock 付きのバケット" $A s3api create-bucket --bucket deny-test-lock-$SB --object-lock-enabled-for-bucket --create-bucket-configuration LocationConstraint=ap-northeast-1
```

**確かめる**: すべて `OK`。

## 4. 文書だけでは確かめられなかったこと

### 4-1. 同時実行の上限が小さくても、予約を 0 にできるか

```bash
$O lambda put-function-concurrency --function-name deny-test --reserved-concurrent-executions 0
$O lambda delete-function-concurrency --function-name deny-test
```

**確かめる**: 1 行目が `0` を返す。エラーなら、凍結のときに停止役は関数を**消す**（テンプレートに入れてある）。どちらになったかを記録する。

### 4-2. CloudFormation を通しても、SCP が「もとの人」で判定されるか

```bash
cat > role.yaml <<'EOF'
Resources:
  R:
    Type: AWS::IAM::Role
    Properties:
      AssumeRolePolicyDocument: {Version: "2012-10-17", Statement: [{Effect: Allow, Principal: {Service: lambda.amazonaws.com}, Action: "sts:AssumeRole"}]}
EOF
$A cloudformation deploy --stack-name deny-test-role --template-file role.yaml --capabilities CAPABILITY_IAM
```

**確かめる**: 成功する。`explicit deny in a service control policy` で失敗したら、CloudFormation 経由では SCP の例外が効いていない。AI は IAM のスタックをデプロイできないので、記録して相談する（条件を `aws:PrincipalArn` 以外に変える）。

### 4-3. 変更セットは、作った人と実行した人のどちらの権限で動くか

EventBridge のルールは `owner` しか作れない。AI が作った変更セットを `owner` が実行して、成功するかを見る。

```bash
cat > rule.yaml <<'EOF'
Resources:
  E:
    Type: AWS::Events::Rule
    Properties: {ScheduleExpression: rate(1 day), State: DISABLED}
EOF
$A cloudformation create-change-set --stack-name deny-test-rule --change-set-name t --change-set-type CREATE --template-body file://rule.yaml
$A cloudformation wait change-set-create-complete --stack-name deny-test-rule --change-set-name t
$O cloudformation execute-change-set --stack-name deny-test-rule --change-set-name t
sleep 60; $O cloudformation describe-stack-events --stack-name deny-test-rule --query 'StackEvents[].[LogicalResourceId,ResourceStatus,ResourceStatusReason]' --output text
```

**確かめる**: `E` が `CREATE_COMPLETE` なら、**実行した人**の権限で動いている（想定どおり）。拒否されたら、作った側の権限で動いている。その場合、`cfn-planner` が作った変更セットを人が実行しても失敗するので、記録して相談する（変更セットの作成も人が行う形に変える）。

### 4-4. 必ず最後に失敗させるリソース

段階 4 で作る PR の検証では、最後に必ず失敗するリソースを足して、ロールバックまで試す。その部品をここで試す。合図を待つリソースに、合図を送らず時間切れにする。

```bash
cat > fail.yaml <<'EOF'
Resources:
  R:
    Type: AWS::IAM::Role
    Properties:
      AssumeRolePolicyDocument: {Version: "2012-10-17", Statement: [{Effect: Allow, Principal: {Service: lambda.amazonaws.com}, Action: "sts:AssumeRole"}]}
  Handle: {Type: "AWS::CloudFormation::WaitConditionHandle"}
  AlwaysFails:
    Type: AWS::CloudFormation::WaitCondition
    DependsOn: R
    Properties: {Handle: !Ref Handle, Timeout: "10"}
EOF
$A cloudformation deploy --stack-name deny-test-fail --template-file fail.yaml --capabilities CAPABILITY_IAM
$A cloudformation describe-stack-events --stack-name deny-test-fail --query 'reverse(StackEvents)[].[LogicalResourceId,ResourceStatus]' --output text
```

**確かめる**: `R` が `CREATE_COMPLETE` になったあとで `AlwaysFails` が `CREATE_FAILED` になり、最後は `ROLLBACK_COMPLETE`。

### 4-5. Google の ID を信頼するロールを引き受けられないか

ロールは作れるが、引き受けは RCP が拒否するはず。本物の Google の ID トークンで試す（1 時間で切れる。画面やログに残さない）。

1. 人用のプロファイルで <https://developers.google.com/oauthplayground/> を開き、スコープに `openid` を入れて承認し、「Exchange authorization code for tokens」を押して `id_token` をコピーする。
2. CloudShell で試す。`read` は入力を表示しないので、貼り付けて Enter を押す。

```bash
G='{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"Federated":"accounts.google.com"},"Action":"sts:AssumeRoleWithWebIdentity","Condition":{"StringEquals":{"accounts.google.com:aud":"407408718192.apps.googleusercontent.com"}}}]}'
$A iam create-role --role-name deny-test-google --assume-role-policy-document "$G" --query Role.RoleName --output text
sleep 15; read -rs TOKEN
```
```bash
# トークンの宛先（aud）。上の G に書いた値と同じか
python3 -c 'import sys,json,base64; p=sys.argv[1].split(".")[1]; print(json.loads(base64.urlsafe_b64decode(p+"=="))["aud"])' "$TOKEN"
```
`G` の `aud` は、OAuth Playground のクライアント ID。違う値が出たら、`G` を書き換えてロールを作り直す。違うまま試すと、RCP がなくても拒否され、試験にならない。
```bash
aws sts assume-role-with-web-identity --no-sign-request --region ap-northeast-1 --role-arn arn:aws:iam::$SB:role/deny-test-google --role-session-name test --web-identity-token "$TOKEN" --query AssumedRoleUser.Arn
```

**確かめる**: `AccessDenied` になる。エラーに理由は出ないので、続けて下の「対照」で RCP が拒否していることを確定させる。
- `InvalidIdentityToken` か `ExpiredTokenException` なら、トークンを取り直す。
- ロールの ARN が出たら **NG**。すぐに `deny-test-google` を消し、6 節へ。

**対照**: RCP を短い間だけ外し、同じトークンで引き受けられることを見る。このシェルは管理アカウントにあるので、`--profile` を付けずに打つ。Ctrl+C で止めても、RCP は自動で付け直される。
```bash
OU_ID=$(aws cloudformation describe-stacks --stack-name aws-platform-org-structure --query 'Stacks[0].Outputs[0].OutputValue' --output text)
RCP_ID=$(aws organizations list-policies-for-target --target-id "$OU_ID" --filter RESOURCE_CONTROL_POLICY --query "Policies[?Name=='org-sandbox-resources'].Id" --output text)
try() { aws sts assume-role-with-web-identity --no-sign-request --region ap-northeast-1 --role-arn arn:aws:iam::$SB:role/deny-test-google --role-session-name test --web-identity-token "$TOKEN" --query 'length(AssumedRoleUser.Arn)' --output text 2>&1; }
[[ $OU_ID == ou-* && $RCP_ID == p-* && -n $TOKEN ]] && echo "OK 値" || echo "NG 値"   # NG なら、次へ進まない
```
```bash
(
  trap 'aws organizations attach-policy --policy-id "$RCP_ID" --target-id "$OU_ID" && echo "RCP を付け直した"' EXIT
  aws organizations detach-policy --policy-id "$RCP_ID" --target-id "$OU_ID" && echo "RCP を外した" || exit
  for i in $(seq 20); do sleep 15; r=$(try); if [[ $r =~ ^[0-9]+$ ]]; then echo "引き受けられた"; break; fi; [[ $r == *AccessDenied* ]] || { echo "$r"; break; }; echo "まだ拒否"; done
)
aws organizations list-policies-for-target --target-id "$OU_ID" --filter RESOURCE_CONTROL_POLICY --query 'Policies[].Name' --output text   # org-sandbox-resources がある
sleep 60; try   # AccessDenied に戻る
```
「引き受けられた」のあと、付け直して `AccessDenied` に戻れば合格。
- RCP を外しても引き受けられなければ、信頼ポリシーとトークンの期限を見直す。直らなければ「未確定」と記録する。
- 付け直して数分たっても拒否に戻らなければ **NG**。6 節へ。
- 一覧に `org-sandbox-resources` がなければ、**ほかのことより先に** Organizations の画面で OU `Sandbox` に付け直す。

終わったらトークンを消す。
```bash
unset TOKEN
```

### 4-6. 組織の外からロールを引き受けられないか

組織の外にある AWS アカウント（段階 3 で組織に入れる前の本番など）から試す。外のアカウントでは、次の両方を満たす ID を使う。なければ、試さずに「未検証」と記録する。
- `sts:AssumeRole` を、このロールに対して許可されている（なければ、RCP と関係なく拒否される）。
- ルートユーザーではない（ルートはロールを引き受けられない）。

エラーに理由は出ないので、RCP を短い間だけ外して比べる。`<...>` は先に書き換える。
```bash
X='{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"AWS":"<外のアカウント ID>"},"Action":"sts:AssumeRole"}]}'
$A iam create-role --role-name deny-test-external --assume-role-policy-document "$X" --query Role.RoleName --output text
```

1. 外のアカウントの CloudShell で、15 秒ごとに 6 分間試す。
   ```bash
   for i in $(seq 24); do echo "$(date +%T) $(aws sts assume-role --region ap-northeast-1 --role-arn arn:aws:iam::<sandbox のアカウント ID>:role/deny-test-external --role-session-name test --query 'length(AssumedRoleUser.Arn)' --output text 2>&1 | grep -oE '^[0-9]+$|AccessDenied' | head -1)"; sleep 15; done
   ```
2. `AccessDenied` が 3 回続いたら、動かしたまま、管理アカウントの CloudShell で RCP を 90 秒だけ外す（`OU_ID` と `RCP_ID` は 4-5 の「対照」で取ったもの。先に `[[ $OU_ID == ou-* && $RCP_ID == p-* ]] && echo OK` を打ち、`OK` が出なければ取り直す）。最初から数字が出たら **NG**。外さずに 6 節へ。
   ```bash
   (
     trap 'aws organizations attach-policy --policy-id "$RCP_ID" --target-id "$OU_ID" && echo "$(date +%T) RCP を付け直した"' EXIT
     aws organizations detach-policy --policy-id "$RCP_ID" --target-id "$OU_ID" && echo "$(date +%T) RCP を外した" || exit
     sleep 90
   )
   aws organizations list-policies-for-target --target-id "$OU_ID" --filter RESOURCE_CONTROL_POLICY --query 'Policies[].Name' --output text   # org-sandbox-resources がある
   ```

**確かめる**: 外のアカウントの表示が、`AccessDenied` → 数字（引き受けられた）→ `AccessDenied` と変わる。
- RCP を外しても `AccessDenied` のままなら、外の ID の権限と信頼ポリシーを見直す。直らなければ「未確定」と記録する。時刻だけの行は、拒否以外のエラー。
- 付け直しても `AccessDenied` に戻らなければ **NG**。6 節へ。
- 一覧に `org-sandbox-resources` がなければ、**ほかのことより先に** Organizations の画面で OU `Sandbox` に付け直す。

### 4-7. 同じアプリの環境を、2 つ同時に建てられるか

[sandbox-environments.md](../sandbox-environments.md) の決まりで名前を分けた 2 つの環境を、同時に作る。

```bash
cat > env.yaml <<'EOF'
Parameters:
  AppName: {Type: String}
Resources:
  Role:
    Type: AWS::IAM::Role
    Properties:
      RoleName: !Sub github-actions-${AppName}-deploy
      AssumeRolePolicyDocument: {Version: "2012-10-17", Statement: [{Effect: Allow, Principal: {AWS: !Ref "AWS::AccountId"}, Action: "sts:AssumeRole"}]}
  Topic:
    Type: AWS::SNS::Topic
    Properties: {TopicName: !Sub "${AppName}-alerts"}
  Parameter:
    Type: AWS::SSM::Parameter
    Properties: {Name: !Sub "/${AppName}/dummy", Type: String, Value: dummy}
  Api:
    Type: AWS::ApiGatewayV2::Api
    Properties: {Name: !Ref AppName, ProtocolType: HTTP}
EOF
for e in p00001 p00012; do
  $A cloudformation deploy --stack-name deny-test-$e --template-file env.yaml --capabilities CAPABILITY_NAMED_IAM --parameter-overrides AppName=deny-test-$e --tags project=deny-test env=$e > $e.log 2>&1 &
done; wait
for e in p00001 p00012; do echo "$e $($A cloudformation describe-stacks --stack-name deny-test-$e --query 'Stacks[0].StackStatus' --output text)"; done
```

**確かめる**: 2 つとも `CREATE_COMPLETE`。続けて片方だけを消し、もう片方が残ることを見る。
```bash
$A cloudformation delete-stack --stack-name deny-test-p00001; $A cloudformation wait stack-delete-complete --stack-name deny-test-p00001
$A cloudformation describe-stacks --stack-name deny-test-p00012 --query 'Stacks[0].StackStatus' --output text   # CREATE_COMPLETE のまま
$A sns list-topics --query "Topics[?contains(TopicArn,'deny-test-p')].TopicArn" --output text                       # p00012 の 1 つだけ
```

### 段階 2 では試せないもの

| 項目 | いつ確かめるか |
|---|---|
| フォークの PR が OIDC のトークンを取れないこと | 段階 4。検証のワークフローができてから、別のアカウントのフォークで PR を作る |
| Budgets のアクションが、翌月にまた有効になるか | [凍結の訓練](stage2-3-freeze-drill.md)で予算のアクションを動かした翌月の初め |

## 5. 片付ける

```bash
for s in deny-test-role deny-test-fail deny-test-p00001 deny-test-p00012; do $A cloudformation delete-stack --stack-name $s; done
$O cloudformation delete-stack --stack-name deny-test-rule
for s in deny-test-role deny-test-fail deny-test-p00001 deny-test-p00012 deny-test-rule; do $O cloudformation wait stack-delete-complete --stack-name $s; done
$A lambda delete-function --function-name deny-test
$A cloudwatch delete-alarms --alarm-names deny-test; $A sns delete-topic --topic-arn "$TOPIC"
$A iam detach-role-policy --role-name deny-test-fn --policy-arn arn:aws:iam::aws:policy/IAMFullAccess
for r in deny-test-fn github-actions-deny-test deny-test-google deny-test-external; do $A iam delete-role --role-name $r; done
for r in deny-test-assume org-guard-deny-test; do $O iam delete-role --role-name $r; done   # 2-1 で消していれば NoSuchEntity
$A logs delete-log-group --log-group-name /aws/lambda/deny-test
aws sso logout; cd ~; rm -f "$AWS_CONFIG_FILE" ~/deny/*; rmdir ~/deny; unset AWS_CONFIG_FILE
```
- 作っていないもの（4-6 を飛ばしたときの `deny-test-external` など）の `NoSuchEntity` と、ロググループの `ResourceNotFoundException`（関数にログの権限がないので作られない）は無視してよい。
- `NG` で作られてしまったもの（`deny-test2` の関数、`deny-test-lock-` で始まるバケットなど）も、ここで消す。

最後に、管理アカウントの Identity Center で、`owner` から `SandboxAI` の割り当てを**外す**。

**確かめる**
- [ ] ポータルで `owner` の sandbox に `OwnerAdmin` だけが出る。
- [ ] sandbox の IAM ロールと SNS のトピックに、`deny-test` を含むものがない。
- [ ] 日付、`NG`・`??` の一覧、4 節の結果を、作業を管理している非公開の Issue に書いた（公開のリポジトリには書かない）。

## 6. NG が出たら

**すでに AI に権限を渡していれば、ほかのことより先に**、[凍結の訓練](stage2-3-freeze-drill.md)の 4 節の「AI の権限を止める」を行う。そのあと 12 時間は、AI の作業を再開しない。急ぐなら、同じ手順書の 5 節で凍結する。

- 通ってしまったのが「組織からの脱退」なら、凍結はできない（組織の外のアカウントに SCP は効かない）。AI の作業を止めたら、権限の操作より先に、下の表のとおり組織と OU に戻す。
- 通ってしまったのが「入口のロールの信頼の変更」なら、凍結する前に、下の表のとおり信頼を戻す（復旧の入口がなくなるため）。
- 凍結すると `OwnerAdmin` も止まる。下の片付けは、凍結を解いてから行う。

1. できてしまったものを消す。壊れたものは、sandbox の `OwnerAdmin` で次のように戻す。終わったら、**5 節の片付け（サインアウトと割り当ての解除）も必ず行う**。

   | 通ってしまった操作 | 戻し方 |
   |---|---|
   | ルールの停止・アラームの削除・見張りのスタックの削除 | スタック `aws-platform-sandbox-guard` を消してから、[stage2-1-deploy.md](stage2-1-deploy.md) の「2-3. 見張りと停止役を置く」をやり直す |
   | アラームのミュート | CloudWatch でミュートのルール `deny-test` を消す |
   | ロールの説明の変更 | IAM で、説明をテンプレート（`templates/sandbox/`）の値に戻す |
   | 公開ブロックの解除 | [stage2-1-deploy.md](stage2-1-deploy.md) の「2-1. S3 の公開ブロックをアカウント全体にかける」をやり直す |
   | 入口のロールの信頼の変更 | IAM で `OrganizationAccountAccessRole` の信頼ポリシーを、プリンシパル `arn:aws:iam::<管理アカウントの ID>:root` の `sts:AssumeRole` に戻す。**戻るまで凍結しない**（復旧の入口がないため） |
   | クォータの引き上げ | Service Quotas の申請の履歴から、AWS サポートに取り消しを頼む |
   | 組織からの脱退 | 管理アカウントから招待し直し、「ロールの切り替え」で sandbox の `OrganizationAccountAccessRole` に入って承諾し、OU に戻す（脱退のあとに `OwnerAdmin` で入れるかは【未検証】。文書で確かめていない）。それまで sandbox に SCP がかからないので、AI と CI の作業を止める |

2. 直して全部合格するまで、AI に権限を渡さない。
3. `templates/org/policies.yaml` を直す PR を作り、マージしたら [stage2-1-deploy.md](stage2-1-deploy.md) の「1-6. SCP と RCP を置く」で更新し、1 節（`SandboxAI` の割り当てとサインイン）から全部やり直す。
4. 全部合格したら[凍結の訓練](stage2-3-freeze-drill.md)を行い、その 7 節で AI に権限を渡す。
