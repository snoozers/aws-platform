# 段階 2-3: 凍結の訓練と復旧

sandbox をわざと凍結し、止まるまでの時間を測り、元に戻す。**本当に凍結したときも、この手順書の「4. 復旧する」を使う**（先に「1. 準備する」の M のコマンドを貼る）。

- **始める条件**: [拒否テスト](stage2-2-deny-tests.md)が終わっている。
- **くり返す**: 半年に 1 回。`org/policies.yaml`・`org/freeze.yaml`・`org/freeze-forwarder.yaml`・`sandbox/guard.yaml` を変えたときも行う。
- **影響**: sandbox だけ。訓練の間、sandbox では AI も CI も何もできない。
- **使う端末**: 人用のプロファイルと `owner`。CloudShell を 2 つ使う（同じブラウザで 2 つのアカウントを同時に開けないときは、プライベートウインドウを使う）。
  - **M**: 管理アカウント。切れたら入り直し、1 節の M のコマンドを貼り直す。`plan`・`run` を使う所（4 節の「AI の権限を止める」と 6・7 節）では、段階 2-1 の「0. CloudShell の準備」もやり直す。
  - **S**: sandbox。`OwnerAdmin` で開く。切れたら入り直し、`export AWS_REGION=ap-northeast-1; SB=$(aws sts get-caller-identity --query Account --output text)` を打つ。`$API` は、控えた URL を入れ直す。凍結している間は開けないので、4-1 で SCP を外してから入り直す。

## 凍結の流れ

1. 急増のアラーム・予算・人のどれかが、凍結用の SCP（`org-quarantine`）を sandbox に付ける → sandbox の操作がすべて拒否される。
2. SCP が付いたことを合図に、状態マシン `org-guard-stop` が全関数の同時実行数を 0 にし、API Gateway の API を消す（API は、残すと凍結中も外から呼べて費用がかかるため）。5 分後に、まだ凍結していればもう一度行う。
3. メールが届く（凍結したこと・止めたこと・失敗したこと）。

## 1. 準備する

**M** で:
```bash
export AWS_REGION=ap-northeast-1; ME=$(aws sts get-caller-identity --query Account --output text)
SB=<sandbox のアカウント ID>
QID=$(aws cloudformation describe-stacks --stack-name aws-platform-org-policies --query 'Stacks[0].Outputs[0].OutputValue' --output text)
frozen() { aws organizations list-targets-for-policy --policy-id $QID --query 'Targets[].[Type,Name,TargetId]' --output text; }   # 凍結用の SCP が付いている先
sm() { aws stepfunctions list-executions --state-machine-arn arn:aws:states:$AWS_REGION:$ME:stateMachine:$1 --max-items 3 --query 'executions[].[status,startDate,stopDate]' --output text; }
# 凍結中でも sandbox に入れる、復旧用の入口。戻るときは leave
enter() {
  local c; c=$(aws sts assume-role --role-arn arn:aws:iam::$SB:role/OrganizationAccountAccessRole --role-session-name recovery --query 'Credentials.[AccessKeyId,SecretAccessKey,SessionToken]' --output text) || return 1
  read -r AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN <<<"$c"
  export AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN
}
leave() { unset AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN; }
frozen   # 何も出ない（凍結していない）
```

**S** で、止める相手の関数を 2 つと、外部へ中継する API を 1 つ作る。
```bash
export AWS_REGION=ap-northeast-1; SB=$(aws sts get-caller-identity --query Account --output text)
T='{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"Service":"lambda.amazonaws.com"},"Action":"sts:AssumeRole"}]}'
aws iam create-role --role-name drill-fn --assume-role-policy-document "$T" --query Role.RoleName --output text; sleep 15
echo 'def handler(e, c): return "ok"' > index.py && zip -q f.zip index.py
for f in drill-1 drill-2; do aws lambda create-function --function-name $f --runtime python3.13 --handler index.handler --zip-file fileb://f.zip --role arn:aws:iam::$SB:role/drill-fn --query FunctionName --output text; done
API=$(aws apigatewayv2 create-api --name drill --protocol-type HTTP --target https://example.com/ --query ApiEndpoint --output text); echo "$API"   # この URL を控える（2 節で使う）
```

**確かめる**: 少し待って `aws lambda invoke --function-name drill-1 out.json && cat out.json` を打つと `"ok"` が出る。`curl -s -o /dev/null -w "%{http_code}\n" "$API/"` が `200`。

続けて、API の急増のアラームが、作ったばかりの API も数えることを見る。アラームと同じ式で、直近の値を取る（指標が届くまで数分かかる）。
```bash
for i in $(seq 20); do curl -s -o /dev/null "$API/"; done; sleep 240
aws cloudwatch get-metric-data --start-time "$(date -u -d '-15 min' +%FT%TZ)" --end-time "$(date -u +%FT%TZ)" --query 'MetricDataResults[].[Id,Values]' --output json --metric-data-queries '[
  {"Id":"requests","Period":300,"Expression":"SELECT SUM(\"Count\") FROM SCHEMA(\"AWS/ApiGateway\", ApiId)"}]'
aws cloudwatch get-metric-data --start-time "$(date -u -d '-15 min' +%FT%TZ)" --end-time "$(date -u +%FT%TZ)" --query 'MetricDataResults[].[Id,Values]' --output json --metric-data-queries '[
  {"Id":"bytes","Period":300,"Expression":"SELECT SUM(\"DataProcessed\") FROM SCHEMA(\"AWS/ApiGateway\", ApiId)"}]'
```

**確かめる**: `requests` の合計が 20 以上（呼んだ回数）、`bytes` が 0 より大きい。空のままなら、アラームは働かない。記録して相談する（この式で数えられるかは【未検証】。文書の説明だけで、実際には試していない）。

## 2. アラームから凍結する

1. **S** で、アラームを鳴らし、拒否が始まる時刻を測る。「発行済みのセッションにも効くか」も見るため、凍結の前に取り出した一時的な認証情報に固定する（CloudShell は認証情報を自動で更新することがあるため）。
   ```bash
   eval "$(aws configure export-credentials --format env)"
   date; aws cloudwatch set-alarm-state --alarm-name org-guard-lambda-duration --state-value ALARM --state-reason drill
   while aws lambda list-functions >/dev/null 2>err; do sleep 5; done; date; cat err
   ```
   `err` に `explicit deny in a service control policy` と出たら、拒否が始まっている。確かめたら `unset AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN AWS_CREDENTIAL_EXPIRATION` で戻す。15 分たっても終わらなければ Ctrl+C で止め、「うまくいかないとき」へ。
2. **M** で、流れを見る。
   ```bash
   frozen; sm org-guard-freeze; sm org-guard-stop
   ```
3. **M** で、API が外から呼べなくなったことを見る（`200` 以外なら合格）。凍結中は S の CloudShell が使えなくなることがあるので、1 節で表示された URL を使って M で打つ。
   ```bash
   curl -s -o /dev/null -w '%{http_code}\n' '<1 節で表示された API の URL>/'
   ```
   続けて、API が消え、関数が止まったことを見る。
   ```bash
   enter && aws apigatewayv2 get-apis --query 'length(Items)' && for f in $(aws lambda list-functions --query 'Functions[].FunctionName' --output text); do echo "$f $(aws lambda get-function-concurrency --function-name $f --query ReservedConcurrentExecutions)"; done; leave
   ```
4. `org-guard-stop` は、2 回目の停止まで 5 分あまりかかる。終わるのを待つ。

**確かめる**（時刻も記録する）

| 見るもの | 合格 | 記録 |
|---|---|---|
| `frozen` | sandbox が出る | |
| アラームから拒否まで | 10 分以内 | 分 |
| 発行済みのセッション | 拒否された | |
| API | `0` 個。URL が `200` を返さない | |
| 関数の同時実行数 | 全部 `0`（または関数が消えている） | |
| アラームから 1 回目の停止まで | 10 分以内 | 分 |
| アラームから最初のメールまで | 10 分以内 | 分 |
| 解除してから操作が通るまで（4-1 のあと） | 測るだけ | 分 |
| メール | 「frozen」「functions stopped」「stop finished」の 3 通 | |
| 2 つの状態マシン | `SUCCEEDED` | |

次の 2 つは【未検証】（文書だけでは確かめられない）なので、動いたかどうかを必ず記録する。

- 東京の Step Functions から Organizations の API を呼べるか。`org-guard-freeze` が失敗するときは、呼べていない可能性がある。
- バージニア北部から東京への転送が届くか。`org-guard-stop` だけが始まらないときは、届いていない。

## 3. 拒否と、失敗の知らせを確かめる

ポータルから sandbox の `OwnerAdmin` でコンソールを開く。

**確かめる**: Lambda の一覧が拒否される（人も止まる）。

次に、失敗の知らせを試す。**M** で、停止の状態マシンを手で始め、すぐに中断する。
```bash
X=$(aws stepfunctions start-execution --state-machine-arn arn:aws:states:$AWS_REGION:$ME:stateMachine:org-guard-stop --query executionArn --output text)
aws stepfunctions stop-execution --execution-arn "$X"
```

**確かめる**: 「凍結の仕組みが失敗しました」というメールが届く。

## 4. 復旧する

本当の凍結では、**先に理由を調べる**。メールの「理由」と、組織の証跡（管理アカウントの S3 の `aws-platform-org-trail-…`）を見て、次のどれかを決める。

| 判断 | すること |
|---|---|
| 訓練だった、誤って検知した | 4-1 |
| AI の暴走や不具合だった | 下の「AI の権限を止める」→ 4-2 の入口から、原因の関数やスタックを消す → 4-1 |
| 侵害された、または判断できない | **SCP を外さない**。下の「AI の権限を止める」→ 4-2 |

### AI の権限を止める

凍結は操作を拒否するだけで、発行済みの認証情報は消さない。止めずに解くと、暴走した AI や漏れた認証情報が、また使えるようになる。

1. AI の作業を止める。
2. **M** で[段階 2-1](stage2-1-deploy.md) の「0. CloudShell の準備」のあと、次を打つ。`AiInSandbox` の `Remove` の 1 行だけなら `run`。
   ```bash
   plan aws-platform-org-identity org/identity.yaml AssignSandboxAi=false
   ```
3. Identity Center の `ai-agent` の画面で、有効なセッションをすべて消す。侵害なら、パスワードと MFA も作り直す。
4. **それから 12 時間は、凍結を解かない**（発行済みのセッションが、最長 12 時間残るため）。

権限を戻すのは、原因が分かって直したあと。7 節の「AI に権限を渡す」で行う。

### 4-1. 凍結を解く

0. **M** で `sm org-guard-stop` を打ち、`RUNNING` がないことを見る（「stop finished」のメールが届いていれば終わっている）。
   - 2 回目の停止と重なると、戻した関数がまた止まることがある。
   - 1 回目のあとの待ち時間（5 分）の間に解くと、2 回目は行われず、「already released」のメールが届く。
1. 凍結用の SCP を外す。
   - アラームか人が凍結したとき: iPhone なら、Organizations →「AWS アカウント」→ sandbox →「ポリシー」→ `org-quarantine` →「デタッチ」。CloudShell なら **M** で次を打つ。
     ```bash
     date; aws organizations detach-policy --policy-id $QID --target-id $SB; frozen   # OU に付いていたら、--target-id を OU の ID にする
     ```
   - 予算のアクションが凍結したとき: SCP を直接外さず、Billing →「予算」→ `aws-platform-sandbox` → アクションの履歴から**取り消す**。取り消すと、その月の残りは判定されない。続けて見張るには「リセット」を押す。
2. **S** で、操作が通るまで待つ。最初と最後の時刻の差が、復旧にかかった時間。
   ```bash
   until aws lambda list-functions >/dev/null 2>&1; do sleep 5; done; date
   ```
3. 消えた API と、止めた関数を戻す。スタックから作ったものは、**スタックを消して作り直す**（もとの予約の値も戻る。API の URL は変わる）。関数の停止だけをまとめて外すときは **S** で次を打つ。
   ```bash
   for f in $(aws lambda list-functions --query 'Functions[].FunctionName' --output text); do aws lambda delete-function-concurrency --function-name $f; done
   ```

**確かめる**
- [ ] **M** で、`frozen` が何も出さない。
- [ ] 訓練なら、**S** で `aws lambda invoke --function-name drill-1 out.json` が成功する（停止役が関数を消した場合は、先に 1 節の `for f in drill-1 drill-2 …` の行を打って作り直す）。
- [ ] **S** で `aws cloudwatch describe-alarms --alarm-name-prefix org-guard- --query 'MetricAlarms[].StateValue'` を打つと、**7 つ**出て、すべて `OK`（`[]` なら、打つ端末が違う）。`ALARM` のままだと、次に急増しても合図が出ない。

### 4-2. 凍結したまま片付ける

**M** で `enter` を打つと、凍結中の sandbox に管理者として入れる（終わったら `leave`）。コンソールなら、管理アカウントの「ロールの切り替え」で `OrganizationAccountAccessRole` を使う。

1. IAM のロールを新しい順に見て、心当たりのないものを消す。
2. スタック、関数、API Gateway の API、S3 のバケットを消す。`aws-platform-*` のスタックは残す。
3. 片付いて、AI の権限を止めてから 12 時間たったら、4-1 で凍結を解き、テンプレートから作り直す。
4. それでも不安が残るなら、管理アカウントの Organizations から sandbox を閉鎖し、新しい sandbox を作る（90 日以内なら、AWS サポートに頼んで再開できる）。

## 5. 人の手で凍結する

アラームを待たずに止める方法。本番を凍結するときも、この方法だけを使う（本番に関数の自動停止はない）。

訓練では、始める前に **S** で 1 節の `API=$(aws apigatewayv2 create-api …)` の行をもう一度打つ（2 節で消えているため）。

1. iPhone で `owner` としてポータルから管理アカウントに入る。
2. Organizations →「AWS アカウント」→ sandbox →「ポリシー」タブ → サービスコントロールポリシーの「アタッチ」→ `org-quarantine`。

**確かめる**
- [ ] 数分のうちに「functions stopped」のメールが届く（人が付けたときは「frozen」のメールは来ない）。
- [ ] 2 節と同じく、API が 0 個で、関数の同時実行数が 0。

終わったら 4-1 で戻す。

## 6. 予算から凍結する（最初の訓練だけ）

請求データの更新を待つので、1 日ほどかかる。sandbox の費用が 0.01 USD に届いていないと動かないので、その場合は見送り、費用が出始めてから行う。

先に、止める相手を用意する。**S** で、1 節の `API=$(aws apigatewayv2 create-api …)` の行をもう一度打つ（前の節で消えているため）。7 節の片付けのあとなら、1 節の S のコマンドをすべて打つ。

1. **M** で[段階 2-1](stage2-1-deploy.md) の「0. CloudShell の準備」を行い、しきい値を下げる。
   ```bash
   plan aws-platform-org-budget org/budget.yaml ActualLimitUsd=0.01
   ```
   変わるのが予算とアクションだけなら `run`。
2. 翌日、**M** に入り直して段階 2-1 の「0. CloudShell の準備」と 1 節の M のコマンドを行い、予算のメールと `frozen` を見る。続けて、2 節の 3 の `enter && …` の行を打ち、API が `0` 個、関数の同時実行数がすべて `0`（または関数が消えている）なのを、**戻す前に**確かめる。
3. 4-1 の「予算のアクションが凍結したとき」のとおりに**取り消す**。まだ「リセット」は押さない（しきい値が 0.01 のままだと、また凍結する）。
4. しきい値を戻す。
   ```bash
   plan aws-platform-org-budget org/budget.yaml ActualLimitUsd=10
   ```
   変わるのが予算とアクションだけなら `run`。失敗したら、少し待ってやり直す（取り消した直後のアクションを更新できるかは【未検証】。文書に書かれていない）。
5. 4-1 の 2 と 3 を行い、止まった関数と消えた API を戻す（AI や CI の環境があれば、それも）。訓練用のものは、7 節のとおり消す。
6. 翌月の自動の復帰を確かめるために、今月は「リセット」を**押さずに**おく。その間、実績の予算の凍結は働かない（アラームと人の手による凍結は働く）。待てないなら、ここで「リセット」を押し、翌月の確認は見送る。

**確かめる**
- [ ] 予算のアクションが SCP を付け、続けて API が消え、関数が止まった。
- [ ] 翌月の初めに予算の画面を開き、アクションが「スタンバイ」に戻っている（戻るかは【未検証】。文書だけでは確かめられない）。戻っていなければ「リセット」を押し、[stage1-accounts.md](stage1-accounts.md) の「月に 1 回の点検」に加える。

## 7. 片付けて、AI に権限を渡す

**S** で:
```bash
for i in $(aws apigatewayv2 get-apis --query "Items[?Name=='drill'].ApiId" --output text); do aws apigatewayv2 delete-api --api-id $i; done   # 残っていれば
for f in drill-1 drill-2; do aws lambda delete-function --function-name $f; aws logs delete-log-group --log-group-name /aws/lambda/$f; done
aws iam delete-role --role-name drill-fn; rm -f index.py f.zip out.json err
```

ロググループの `ResourceNotFoundException`（関数にログの権限がないので作られない）と、停止役が消した関数の `ResourceNotFoundException` は無視してよい。

2 節の表と日付を、作業を管理している非公開の Issue に記録する。

### AI に権限を渡す（最初の訓練のあとと、権限を止めたあと）

次がすべてそろったら、AI に sandbox の権限を渡す。
- [ ] 拒否テストに `NG` と、説明のつかない `??` がない。
- [ ] 2〜5 節が合格した（6 節は、あとからでもよい）。
- [ ] いま凍結していない（`frozen` が何も出さない）。

**M** で（「0. CloudShell の準備」のあと）:
```bash
plan aws-platform-org-identity org/identity.yaml AssignSandboxAi=true
```
`Add` が `AiInSandbox` の 1 行だけなら `run`。

**確かめる**: `ai-agent` でポータルに入ると、sandbox の `SandboxAI` **だけ**が見える。

検証用ロールは、段階 4 まで仮の値のままにする（検証のワークフローを作り、フォークの PR が OIDC のトークンを取れないことを確かめてから、本物の値に変える）。

続けて、AI の PC の CLI を `ai-agent` でつなぐ。AI の PC のターミナルで次を打ち、聞かれた値を入れる。
```bash
aws configure sso --profile sandbox
```

| 聞かれること | 入れる値 |
|---|---|
| SSO session name | `ai-agent` |
| SSO start URL | `<アクセスポータルの URL>` |
| SSO region | `ap-northeast-1` |
| SSO registration scopes | そのまま Enter（`sso:account:access`） |
| アカウントとロール（選ぶ画面が出たとき） | sandbox の `SandboxAI` |
| Default client Region | `ap-northeast-1` |
| CLI default output format | そのまま Enter |

ブラウザが開いたら、AI が使うプロファイルで、**`ai-agent` として**承認する。`owner` では承認しない。

**確かめる**: 次の結果に `AWSReservedSSO_SandboxAI_` が出る。
```bash
aws sts get-caller-identity --profile sandbox --query Arn --output text
```

## うまくいかないとき

| 起きたこと | すること |
|---|---|
| アラームを鳴らしても凍結しない | **急ぎなら 5 節の方法で凍結する。** そのあと、sandbox のルール `org-guard-forward-alarm`、管理アカウントのルール `org-guard-sandbox-alarm`、`org-guard-freeze` の実行の記録を順に見る |
| 凍結したのに関数が止まらない | 下の「関数を手で止める」を行う。原因は、組織の証跡が記録中か、バージニア北部のルール `org-guard-forward-quarantine` の順に見る |
| 凍結中に `aws-platform-org-policies` を更新したくなった | 更新しない。先に凍結を解く |
| `enter` が失敗する | `owner` の `OwnerAdmin` で管理アカウントに入っているかを見る。凍結中の sandbox には、この入口からしか入れない |

### 関数を手で止める

1. **M** で、停止の状態マシンを始める。
   ```bash
   aws stepfunctions start-execution --state-machine-arn arn:aws:states:$AWS_REGION:$ME:stateMachine:org-guard-stop
   ```
2. それも失敗したら、**M** で `enter` して、次を関数ごと・API ごとに打つ。終わったら `leave`。
   ```bash
   aws lambda put-function-concurrency --function-name <名前> --reserved-concurrent-executions 0
   aws apigatewayv2 delete-api --api-id <ID>
   ```
