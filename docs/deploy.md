# デプロイの決まりと、本番の CloudTrail の手順

このリポジトリのスタックは、**人（`owner`）が変更セットの中身を見てから実行する**。GitHub Actions からは実行しない。

| 場所 | テンプレート | 手順 |
|---|---|---|
| 管理アカウント | `templates/org/` | [runbooks/stage2-1-deploy.md](runbooks/stage2-1-deploy.md) |
| sandbox | `templates/account/`・`templates/sandbox/` | 同上 |
| 本番の CloudTrail | `templates/cloudtrail.yaml` | このページの 1 |

スタックの一覧は [README.md](../README.md) の「スタック」、デプロイに必要な権限は [cloudformation-permissions.md](cloudformation-permissions.md) にある。

## 共通の決まり

- デプロイ、リソースの作成・変更・削除は、作業の前に必ず確認を取る。
- 変更は必ず変更セットで行う。中身（作る・変える・作り直すリソース）を確かめてから実行する。
- リージョンは `ap-northeast-1`（`org/freeze-forwarder.yaml` だけは `us-east-1`）。
- スタックには、費用の集計用のタグ `project=aws-platform` を付ける（本番の CloudTrail だけは `project=account-baseline`）。アプリの `project=<アプリ名>` と同じキー。スタックのタグは、タグを付けられる中のリソースすべてに広がる。

**人が実行する理由**: ガードレール（SCP、証跡、凍結の仕組み）を自動で変えられるロールを作ると、そのロールがガードレールを外せてしまう。変えられるのを `owner` だけにして、AI と CI には実行の権限を渡さない。

## 1. 本番の CloudTrail の証跡（`account-baseline-cloudtrail`）

`templates/cloudtrail.yaml` は、全リージョンの証跡 `account-baseline-trail` と、記録を置く S3 バケット `account-baseline-cloudtrail-<アカウントID>` を作る。タグは `project=account-baseline`。

`account-baseline-*` は、本番で動いているスタック・証跡・バケットの名前。変えると作り直しになるので、`aws-platform-*` にはそろえない。

### 1.1 準備する

本番に入る身元: 本番を組織に入れたあと（段階 3）は `owner` の `ProdAdmin`。それまでは、本番のアカウントの管理者。

1. 本番のアカウントで CloudShell を開き（右上のリージョンは東京）、`templates/cloudtrail.yaml` をアップロードする（「アクション」→「ファイルのアップロード」）。
2. 最初の作成なら、既存の証跡がないことを確かめる。証跡があれば、管理イベントの写しが 2 つ目になって料金がかかるので、先に相談する。

```bash
aws cloudtrail describe-trails --include-shadow-trails --query "trailList[].[Name,HomeRegion,IsMultiRegionTrail]" --output table
```

### 1.2 変更セットを作って中身を確かめる

最初の作成は `--change-set-type CREATE`、2 回目以降の変更は `UPDATE` にする。変更セットの名前は、日付などで毎回変える。

```bash
STACK=account-baseline-cloudtrail
CS=create-$(date +%Y%m%d%H%M)
aws cloudformation create-change-set \
  --region ap-northeast-1 \
  --stack-name "$STACK" \
  --change-set-name "$CS" \
  --change-set-type CREATE \
  --template-body file://cloudtrail.yaml \
  --tags Key=project,Value=account-baseline
aws cloudformation wait change-set-create-complete --region ap-northeast-1 --stack-name "$STACK" --change-set-name "$CS"
aws cloudformation describe-change-set --region ap-northeast-1 --stack-name "$STACK" --change-set-name "$CS" \
  --query "Changes[].ResourceChange.[Action,LogicalResourceId,ResourceType,Replacement]" --output table
```

- 最初の作成なら、`Add` が 3 行（`TrailBucket`、`TrailBucketPolicy`、`Trail`）並ぶ。
- 更新で `Replacement` が `True` の行があれば、そのリソースが作り直しになる。**バケットが作り直しになる変更は実行しない**（記録は古いバケットに残り、名前が同じなので作成が失敗する）。

### 1.3 実行する

```bash
aws cloudformation execute-change-set --region ap-northeast-1 --stack-name "$STACK" --change-set-name "$CS"
aws cloudformation wait stack-create-complete --region ap-northeast-1 --stack-name "$STACK"   # 更新なら stack-update-complete
aws cloudformation describe-stacks --region ap-northeast-1 --stack-name "$STACK" --query "Stacks[0].StackStatus" --output text
```

実行しないと決めたときは、変更セットを消す。

```bash
aws cloudformation delete-change-set --region ap-northeast-1 --stack-name "$STACK" --change-set-name "$CS"
```

最初の作成が途中で失敗すると、スタックは `ROLLBACK_COMPLETE` になる。バケットは `Retain` なので残ることがある。原因を直してから、空のスタックを削除し、残ったバケットが空なら削除して、もう一度 1.2 から行う。

### 1.4 確かめる

```bash
aws cloudtrail get-trail-status --region ap-northeast-1 --name account-baseline-trail --query "[IsLogging,LatestDeliveryTime,LatestDeliveryError]"
aws cloudtrail describe-trails --region ap-northeast-1 --trail-name-list account-baseline-trail \
  --query "trailList[0].[IsMultiRegionTrail,IncludeGlobalServiceEvents,LogFileValidationEnabled]"
```

- 1 つ目のコマンド: `IsLogging` が `true`、`LatestDeliveryError` が空であること（最初の記録が届くまで 15 分ほどかかる）。
- 2 つ目のコマンド: 3 つとも `true` であること。
- lazy-home の Actions で `security.yml` を既定ブランチから手動で実行し、`aws-audit` のジョブが通ること（CloudTrail の証跡が全リージョンで記録中かも、ここで確かめている）。

### 1.5 削除するとき

スタックを消すと証跡は消えるが、バケットと記録は残る（`DeletionPolicy: Retain`）。記録も消すなら、バケットのバージョンをすべて消してからバケットを消す。アカウントで証跡がなくなると lazy-home の監査が指摘を出すので、消す前に代わりを用意する。
