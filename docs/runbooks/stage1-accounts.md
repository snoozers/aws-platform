# 段階 1: 境界を作る

管理アカウント・sandbox アカウント・AI 用のユーザーを作り、GitHub で「人が承認しないとマージできない」状態にする。
**本番のアカウントとアプリには、この段階では触らない**（例外は 2 つ。本番のルートと IAM ユーザーの、MFA とアクセスキーの確認と整理、アプリのリポジトリの GitHub の設定）。

順番: 始める前に → A（AWS）→ B（GitHub）→ 終わりの条件。

## 始める前に

### 使う端末

**いつも AI が動くブラウザや CLI では行わない。** iPhone か、Claude の拡張機能が入っていない別のブラウザプロファイル（以下「人用のプロファイル」）で行う。人用のプロファイルは、人のアカウント（AWS のルート・本番の IAM ユーザー・`owner`、GitHub の自分のアカウント）だけに使う。

**AI が動く PC で人用のプロファイルを使うときの決まり**（ほかの手順書でも同じ）。拡張機能を入れないだけでは、画面全体を操作する AI からは守れない。

1. 始める前に、画面やブラウザを操作する AI を止める。
2. 終わったら、**GitHub と AWS のアクセスポータルの両方からサインアウト**し、窓を閉じる。ルートか IAM ユーザーで入ったときは、コンソールからもサインアウトする。
3. 承認やマージ、変更セットの実行のように短い操作は、iPhone で行う。PC で開くのは、CloudShell のように文字入力が多いときだけにする。

**手元の CLI の決まり**: 手元の PC の AWS CLI では、`ai-agent` でだけサインインし、`owner` では使わない。サインインのトークンが PC に残り、そのユーザーが入れる全アカウントの認証情報を取り出せるため。`owner` のコマンドは CloudShell で打つ。

例外は、アプリのリポジトリの手順で、本番の IAM ユーザーを使うとき。要るときだけサインインし、`aws login` が示した URL は**人用のプロファイル**で開く。終わったらすぐ、次で認証情報を消す（引き受けたロールの分は別に保存され、`aws logout` だけでは消えない）。

```bash
aws logout --all; rm -rf ~/.aws/cli/cache
```

### 用意するもの

- [ ] メールアドレス（下の「メールアドレス」）
- [ ] 支払い用のカード、SMS を受け取れる電話番号
- [ ] 人の MFA を置くもの。次のどちらか（下の「MFA の置き場所」）
  - セキュリティキー 2 本
  - iPhone だけのパスワード管理アプリと、予備のセキュリティキー 1 本

### メールアドレス

受信箱は 1 つでよい。Gmail の別名（`名前+好きな文字@gmail.com`）で分ける。

| 使う場所 | 条件 | 例 |
|---|---|---|
| 管理アカウントのルート | ほかの AWS アカウントのルートに使っていないもの | `名前+aws-mgmt@gmail.com` |
| sandbox アカウントのルート | 同上。管理アカウントとも別にする | `名前+aws-sandbox@gmail.com` |
| Identity Center の `owner` | ほかの Identity Center のユーザーと別にする | `名前@gmail.com` |
| Identity Center の `ai-agent` | 同上 | `名前+aws-ai@gmail.com` |
| AI 用の GitHub アカウント | ほかの GitHub アカウントに使っていないもの | `名前+github-ai@gmail.com` |

- ルートには、**いまの AWS アカウントと同じものは使えない**。閉鎖したアカウントに登録したままのものも使えない（使いたければ、閉鎖の前にそのアカウントのアドレスを変えておく）。
- AWS は `+` の別名を公式に案内している（[サインインの困りごと](https://docs.aws.amazon.com/signin/latest/userguide/troubleshooting-sign-in-issues.html)）。Identity Center と GitHub も別名を受け付けた（2026-12 に確認。公式文書には書かれていない）。断られたら、別のアドレスを使う。
- Gmail のアドレスの `.` を増減した別名は使わない。どのサービスにどれを使ったか、分からなくなりやすい。

**メールは、AI などに読まれることがある前提で扱う。** メールだけでは入れないように、次の 2 つを必ず守る。

1. 人のアカウントすべて（管理アカウントと本番のルート、本番の IAM ユーザー、`owner`、自分の GitHub）に MFA を付ける。
2. そのパスキーと認証コードを、AI が使うブラウザや PC から使えるようにしない（下の「MFA の置き場所」）。

### MFA の置き場所

**人のアカウントの MFA は、iPhone かセキュリティキーだけに置く。** `ai-agent` と AI 用の GitHub アカウントの MFA は、AI の PC に置いてよい。

**置いてよい場所**: パスキーは、同じ Apple ID・Google アカウント・パスワード管理アプリを使うほかの端末に**同期される**。AI が動く PC に同期される場所（iCloud キーチェーンなど）には、人のパスキーを保存しない。

| 置く場所 | 使えるアカウント | 条件 |
|---|---|---|
| セキュリティキー（いちばん確実） | すべて | 予備を含めて 2 本 |
| iPhone だけに入れたパスワード管理アプリ | すべて | PC にはアプリも拡張機能も入れない。開くたびに Face ID を求める設定にする |
| iPhone だけに入れた認証アプリ | AWS のルート・本番の IAM ユーザー・GitHub だけ（Identity Center では使わない設定にする） | 開くたびに Face ID を求める設定にする |

**予備**: 予備を 1 つ **iPhone の外**に置く。本番の IAM ユーザーだけは、なくしてもルートで登録し直せるので、予備は要らない。すべてを iPhone に置くと、1 台なくしただけで入れなくなる。

- AWS のルートと `owner`: セキュリティキー（AWS には、紙に書ける回復用のコードがない）。
- GitHub: セキュリティキーか、紙に書いた回復用のコード。GitHub は、回復の手段をすべてなくしたアカウントを戻せない。
- 回復用のコードは紙に書いて保管する。PC・Gmail・クラウドのファイルに置かない。

**MFA がなくても入れる道**: 回復の手続きには、メールともう 1 つの条件が要る。メールは読まれる前提なので、もう 1 つのほうを守る。

- AWS のルートは、登録メールの確認と、登録した番号への電話で入れる（[回復の文書](https://docs.aws.amazon.com/IAM/latest/UserGuide/id_credentials_mfa_lost-or-broken.html)）。だから電話を守る。
- GitHub は、メールのコードと、前に使った端末・SSH 鍵・トークンのどれかで回復を申請できる（[回復の文書](https://docs.github.com/en/authentication/securing-your-account-with-two-factor-authentication-2fa/recovering-your-account-if-you-lose-your-2fa-credentials)。審査がある）。だから B-4 で、PC の鍵とトークンを**必ず**消す。

**iPhone を、AI が動く Mac から使えないようにする**: 次の機能があると、iPhone だけに置いても Mac から届く。

- iPhone の電話の設定で、ほかのデバイスでの通話を**オフ**にする。
- iPhone のメッセージの設定で、SMS の転送から Mac を外す。
- iPhone ミラーリングを使わない。設定したことがあれば、iPhone の「AirPlay と連係」の設定で、その Mac を外す。

**使い方**:

- PC の人用のプロファイルでサインインするときは、画面の QR コードを iPhone で読むか、セキュリティキーを挿す。「この端末に保存」は選ばない。
- SMS の認証コードは使わない。

### いまのアカウントの MFA を確かめる

A-1 より先に行う。**本番のアカウントで行うのは、この MFA とアクセスキーの確認と整理だけ。**

1. **本番の AWS のルート**: 人用のプロファイルでルートでサインインする。
   - 右上のメニュー →「セキュリティ認証情報」→「多要素認証 (MFA)」を見る。登録がなければ付ける。2 つ登録し、1 つは iPhone の外（セキュリティキー）にする。
   - すでにあっても、PC から使えるものなら、「MFA の置き場所」のとおりに作り直し、古いほうを消す。
   - 同じ画面で、アクセスキーがゼロ件なのを見る。あれば、使われていないこと（最後に使った日）を確かめて消す。
   - 「アカウント」の画面で、**主な連絡先の電話番号**が自分の iPhone のものなのを見る。
2. **本番の IAM ユーザー**（あれば）: IAM →「ユーザー」→ そのユーザー →「セキュリティ認証情報」を開く。
   - MFA がなければ付ける。PC から使えるものなら、「MFA の置き場所」のとおりに作り直し、古いほうを消す。
   - アクセスキーも、1 と同じように確かめる。
   - PC に残っている認証情報を、「手元の CLI の決まり」のコマンドで消す。
3. **自分の GitHub**: Settings → Password and authentication を開く。
   - 2 要素認証が有効なのを見る。パスキー・セキュリティキー・認証アプリのうち、PC から使えるものを消す。SMS は外す。
   - 回復用のコードを作り直し、「MFA の置き場所」のとおりに保管する（前のものは使えなくなる）。
4. **受信箱の Google アカウント**: 2 段階認証が付いているのを見る。

**確かめる**
- [ ] 本番のルート、本番の IAM ユーザー、自分の GitHub のどれも、サインアウトしてから入り直すと、パスワードだけでは入れない。
- [ ] AI が使う PC のブラウザで、保存済みのパスキーを選ぶ画面に、これらのアカウントが出ない（QR コードかセキュリティキーを求められる）。
- [ ] 別の電話から iPhone にかけても、AI が動く Mac は鳴らない。SMS を送っても、Mac のメッセージに出ない。
- [ ] Mac で iPhone ミラーリングを開いても、iPhone の画面が出ない。
- [ ] 本番のルートに MFA が 2 つあり、1 つはセキュリティキー。GitHub は、セキュリティキーか紙の回復用のコードがある。

### 控えるもの

作業の途中で、次の値をパスワード管理アプリに控える。

| 値 | 出てくる所 |
|---|---|
| 管理アカウントの ID | A-1 |
| 組織 ID（`o-`）、ルートの ID（`r-`） | A-4 |
| Identity Center のアクセスポータルの URL、インスタンスの ARN | A-6 |
| `owner` と `ai-agent` のユーザー ID | A-7 |
| sandbox の名前・メールアドレス・アカウント ID | A-9 |
| Lambda の同時実行の上限 | A-10 |
| このリポジトリとアプリのリポジトリの `sub_claim_prefix` | B-3 の 4 |

---

## A. AWS

### A-1. 管理アカウントを作る

1. 人用のプロファイルで <https://aws.amazon.com/> を開き、アカウントの作成に進む。
2. 「Sign up for AWS (new)」と「(advanced)」が選べるときは、**advanced** を選ぶ。new は AWS が組織とポリシーを管理する方式で、自分で SCP を書くこの構成に合わない。
3. 管理アカウント用のメールアドレス、アカウント名（例: `management`）、パスワード、連絡先、カード、電話番号を入れる。電話番号は自分の iPhone のものにする（MFA をなくしたときの本人確認に使われる）。
4. プランを聞かれたら**有料プラン**を選ぶ。無料プランでも、組織を作った時点で有料プランに上がり、無料クレジットは失効する。
5. サポートは無料のものを選ぶ。
6. 届いた確認メールのリンクを開く。

**確かめる**: コンソールにルートでサインインできる。右上のアカウントのメニューで、アカウント ID を控えた。

### A-2. 管理アカウントのルートに MFA を付ける

**A-1 の直後に続けて行う。** MFA がない間は、メールを読めればパスワードを変えて入れるため。

1. ルートでサインインし、右上のメニュー →「セキュリティ認証情報」を開く。
2. 「多要素認証 (MFA)」→「MFA デバイスの割り当て」→ **パスキーまたはセキュリティキー**で登録する。保存先は「MFA の置き場所」のとおり。
3. 2 つ目の MFA も登録する。どちらか 1 つは、iPhone の外（セキュリティキー）にする。
4. 同じ画面の「アクセスキー」が**ゼロ件**であることを見る。あれば消す（ルートのアクセスキーは作らない）。

**確かめる**: サインアウトし、サインインし直すと MFA を求められる。

### A-3. 請求の画面を owner でも見られるようにする

1. ルートのまま、右上のメニュー →「アカウント」を開く。
2. 「IAM ユーザーおよびロールによる請求情報へのアクセス」→「編集」→ 有効にする。

**確かめる**: 同じ欄が「有効」になっている。

### A-4. 組織を作る

1. ルートのまま、AWS Organizations を開き、「組織を作成する」を押す。CLI ではなくコンソールで作る（コンソールで作ったときだけ、メンバーの脱退と閉鎖を防ぐ SCP が自動で付く）。
2. 管理アカウントのメールアドレスの確認が求められたら、24 時間以内に済ませる。

**確かめる**
- [ ] 「設定」で、機能セットが「すべての機能」になっている。組織 ID を控えた。
- [ ] 「AWS アカウント」で、いちばん上の「Root」の ID（`r-`）を控えた。
- [ ] 「ポリシー」→「サービスコントロールポリシー」が有効で、「Root」に脱退・閉鎖を拒否するポリシーが付いている。付いていなければ、AWS の文書「[Default security controls](https://docs.aws.amazon.com/organizations/latest/userguide/orgs_security_default_controls.html)」のとおり手で付ける。

### A-5. メンバーアカウントのルートを使えなくする

1. ルートのまま IAM を開き、左の「ルートアクセス管理」→「有効にする」を押す。
2. 「ルート認証情報の管理」と「メンバーアカウントでの特権ルートアクション」の両方を選んで有効にする。
3. 委任された管理者のアカウント ID は、「推奨」と出ても**空のまま**にする。入れると、そのメンバーアカウントから、ほかのメンバーアカウントのルートの操作ができるようになる。

これ以降に作るメンバーアカウントは、ルートのパスワードを持たない。sandbox のルートに MFA を付ける作業も要らない。

**確かめる**: 「ルートアクセス管理」の画面で、両方が有効と表示される。

### A-6. Identity Center を有効にする

1. **右上のリージョンを「東京」にする**。あとから変えるには、作り直しが必要になる。
2. IAM Identity Center を開き、「有効にする」を押す。種類は**組織インスタンス**、インスタンス設定は「単一リージョンインスタンス」（Single-Region）。
3. 「設定」で、アクセスポータルの URL とインスタンスの ARN を控える。URL は 3 種類出るので、**IPv4 専用**のものを控える（デュアルスタックは同じ画面への別の入口、発行者 URL は CLI やアプリの設定に使う識別子）。
4. 「設定」→「認証」→「多要素認証」→「設定」で、次のとおりにして保存する。

| 項目 | 選ぶもの |
|---|---|
| MFA を求めるとき | サインインのたび（常時オン） |
| 使える MFA の種類 | セキュリティキーと内蔵の認証（パスキー）。認証アプリは外す |
| MFA を登録していないユーザー | サインイン時に登録を必須にする |

**確かめる**: 「認証」タブに、上の 3 つがそのとおり表示される。

### A-7. owner と ai-agent を作る

**1 から 4 まで続けて行う。** `owner` の登録が済むまでは、メールを読める人が先に登録できてしまうため。

1. Identity Center の「ユーザー」→「ユーザーを追加」で `owner` を作る。メールは自分のもの。パスワードは「メールで設定手順を送る」。
2. 同じように `ai-agent` を作る。メールは、自分が受け取れる別のアドレスにする。
3. それぞれのユーザーの画面で、ユーザー ID を控える。
4. **人用のプロファイル**で `owner` 宛てのメールのリンクを**すぐに**開き、パスワードとパスキーを登録する。パスキーの保存先は「MFA の置き場所」のとおり。続けて、ポータルの「MFA デバイス」の画面から 2 つ目も登録し、どちらか 1 つはセキュリティキーにする。
5. `ai-agent` 宛てのメールのリンクも**人が**開き、パスワードとパスキーを登録する。パスワードは `owner` と別のものにする。`owner` のサインインが残っていると混ざるので、プライベートウインドウで開く。

**確かめる**: 「MFA デバイス」に、`owner` は 2 つ、`ai-agent` は 1 つ載っている。ポータルにサインインすると、パスワードのあとにパスキーを求められる。

### A-8. owner に管理アカウントの権限を渡す（仮）

段階 2 でテンプレートから正式な権限（`OwnerAdmin`）を作るまでの仮のもの。ルートを使い続けないために置く。

1. Identity Center の「許可セット」→「許可セットを作成」→ 事前定義の `AdministratorAccess`。セッションの時間は **1 時間**。
2. 「AWS アカウント」→ 管理アカウントを選ぶ →「ユーザーまたはグループを割り当て」→ `owner` と `AdministratorAccess` を選ぶ。
3. ルートからサインアウトする。**ここから先の AWS の作業は、すべて `owner` で行う。**

**確かめる**
- [ ] `owner` でポータルに入ると管理アカウントが見え、`AdministratorAccess` でコンソールが開く。
- [ ] `ai-agent` でポータルに入ると、アカウントが 1 つも見えない（終わりの条件の「`ai-agent` は、どの AWS アカウントにも入れない」）。

### A-9. sandbox アカウントを作る

1. `owner` で管理アカウントに入り、Organizations →「AWS アカウント」→「AWS アカウントを追加」→「AWS アカウントを作成」。
2. アカウント名（例: `sandbox`）と、sandbox 用のメールアドレスを入れる。IAM ロール名は既定の `OrganizationAccountAccessRole` の**まま**にする（凍結からの復旧に使う）。
3. 名前とメールアドレスを、**一字一句そのまま**控える。段階 2 でテンプレートに取り込むときに使う。

作成には数分かかる。「まだ初期化中」というエラーが出たら、組織を作ってから 1 時間待ってやり直す。

**確かめる**: 一覧に sandbox が「アクティブ」で出ている。アカウント ID を控えた。

### A-10. sandbox に入れることを確かめる

1. `owner` で管理アカウントに入った状態で、右上のメニュー →「ロールの切り替え」を開く。
2. アカウントに sandbox の ID、ロールに `OrganizationAccountAccessRole` を入れて切り替える。
3. リージョンを東京にし、Service Quotas →「AWS Lambda」→「Concurrent executions」の**適用された値**を控える（段階 2 のアラームのしきい値に使う）。
4. 「スイッチバック」で戻る。

**確かめる**: sandbox のコンソールが開き、値を控えた。

---

## B. GitHub

ここからは、GitHub の自分のアカウントで、人用のプロファイルを使う。**番号の順に行う**（B-4 で PC から自分の認証を外すと、そのあとは PC で管理者の操作ができない）。

### B-1. AI 用の GitHub アカウントを作る

GitHub の規約では、無料の個人アカウントは 1 人 1 つだが、自動の作業だけに使う machine account を別に 1 つ持てる。

1. 人用でも AI 用でもない、新しいプロファイル（またはプライベートウインドウ）で、AI 用の GitHub アカウントを作る。登録は**人が**行う。プロフィールに、自動の作業用であることと持ち主を書く。
2. 2 要素認証を有効にする。

リポジトリへの招待は、ルールセットをかけてから行う（B-2 と B-3 の最後）。個人のリポジトリの collaborator は、ルールセットなどの設定は変えられないが、push・PR の作成・承認・マージができる。マージを止めるのはルールセットだけなので、先に招待しない。

**確かめる**: AI 用の GitHub アカウントに、パスワードと 2 要素認証でサインインできる。

### B-2. アプリのリポジトリに CODEOWNERS とルールセットをかける

対象: `snoozers/lazy-home`。始める前に、**開いている PR をすべてマージするか閉じる**。

> **大事**: このあと、自分のアカウントが作った PR は、自分では承認できないのでマージできなくなる。PR は必ず AI 用の GitHub アカウント（か Actions の bot）から出す。
>
> コミットの**作者**は自分のままでよい。GitHub の文書で承認できないとされているのは「PR を作った人」と「最後に push した人」で、コミットの作者ではない。

1. 次の内容の `.github/CODEOWNERS` を足す PR を、いままでどおり作ってマージする。
   ```
   * @snoozers
   ```
2. Settings → Rules → Rulesets で、既定ブランチにかかっている既存のルールセットを開く（なければ「New branch ruleset」）。次のとおりにする。

| 項目 | 値 |
|---|---|
| Enforcement status | Active |
| Bypass list | **空** |
| Target branches | Include default branch |
| Restrict deletions / Block force pushes | オン |
| Require a pull request before merging | オン |
| 　Required approvals | 1 |
| 　Dismiss stale pull request approvals when new commits are pushed | オン |
| 　Require review from Code Owners | オン |
| 　Require approval of the most recent reviewable push | オン |
| Require linear history | **オフ**（オンだとマージコミットが使えない） |
| Require status checks to pass | 既存のチェックをそのまま残す。それぞれの出どころ（source）は「GitHub Actions」を選ぶ |

3. Settings → General → Pull Requests で、「Allow merge commits」だけをオンにし、「Allow squash merging」と「Allow rebase merging」を**オフ**にする。マージコミットなら、もとのコミットが作者ごとそのまま残る（スカッシュはコミットを 1 つにまとめ直し、リベースは作り直す）。
4. Settings → Actions → General の「Approval for running fork pull request workflows from contributors」を「Require approval for all external contributors」にする。
5. Settings → Environments で、監査に使う environment の「Deployment branches and tags」が「Selected branches and tags」で、一覧が**既定ブランチの 1 行だけ**なのを見る。
6. Settings → Collaborators →「Add people」から AI 用の GitHub アカウントを招待し、AI 用の GitHub アカウントで承諾する。

**確かめる**
- [ ] AI 用の GitHub アカウントでアプリのリポジトリの「Settings」タブを開くと、「Secrets and variables」しか出ない（個人のリポジトリの collaborator は、Actions の秘密と変数だけを変えられる）。
- [ ] リポジトリの CODEOWNERS を GitHub で開き、エラーが出ていない。
- [ ] ルールセットの一覧で「Active」になっている。
- [ ] 次の結果が `true false false`。
  ```bash
  gh api repos/snoozers/lazy-home --jq '"\(.allow_merge_commit) \(.allow_squash_merge) \(.allow_rebase_merge)"'
  ```

### B-3. このリポジトリを public にする

順番を守る。**新しいリポジトリ → 点検 → public → 直後の設定 → AI を招待**。

#### 1. 新しいリポジトリを作る

前のリポジトリを改名して public にすると、古い版のファイルが履歴から読める。そこで、いまの内容だけを入れた新しいリポジトリ `aws-platform` を作り、前のものは private のまま残す。GitHub の OIDC の `sub` に入る名前と ID も、ここで決まる。

1. 公開する内容がすべて、前のリポジトリの `main` にマージ済みなのを確かめる。
2. GitHub の「New repository」で `aws-platform` を **Private** で作る。README・.gitignore・ライセンスは**足さない**。
   ハッシュの形式（Choose hash algorithm）を選べるときは **SHA-1** にする。SHA-256 だと、手元のリポジトリ（SHA-1）から push できない。作ったあとでは変えられない（[GitHub の発表](https://github.blog/changelog/2026-12-03-sha-256-git-repositories-are-now-in-public-preview/)）。
3. PC で、前のリポジトリの clone の場所（`git worktree` ではないほう）から、いまの内容だけを写す。
   ```bash
   git switch main && git pull
   NEW=../aws-platform; mkdir "$NEW"
   git archive main | tar -x -C "$NEW"
   cd "$NEW" && git init -b main
   git config user.email
   ```
   出たアドレスが `noreply.github.com` で終わるときだけ、続ける。違うとき、何も出ないときは、GitHub の Settings → Emails に書かれている noreply のアドレスを入れてから続ける（コミットに残り、public になるため）。
   ```bash
   git config user.email '<数字>+snoozers@users.noreply.github.com'
   ```
   ```bash
   git add -A && git commit -m "feat: AWS の組織・アカウントの共通基盤を作る"
   git remote add origin https://github.com/snoozers/aws-platform.git
   git push -u origin main
   ```

**確かめる**
- [ ] `git log --oneline` が 1 行だけ。
- [ ] 新しいリポジトリの Actions で、`lint` と `secrets` が緑。

ここから先の「このリポジトリ」は、新しい `aws-platform` のこと。

#### 2. 点検する

public にすると、**全コミットの履歴、PR、Actions の過去のログ**も誰でも見られるようになる。

1. 新しい `aws-platform` の場所（`cd` した先）で行う。GitHub に、既定ブランチのほかのブランチがないことも見る。
2. 履歴を含めて、秘密を探すツールを流す。
   ```bash
   make secrets      # gitleaks。「no leaks found」なら合格
   ```
3. ツールで見つからないものを、目で見る。1 件でも出たら、中身を確かめる。
   ```bash
   # 12 桁の数字、組織やポリシーの ID、メールアドレス
   git log --all -p | grep -nE '^\+.*(\b[0-9]{12}\b|\bo-[a-z0-9]{10,}|\br-[0-9a-z]{4,}\b|\bp-[0-9a-z]{8,}|[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[a-z]{2,})' | sort -u
   # コミットに載っているメールアドレス（noreply だけなら合格）
   git log --all --format='%ae%n%ce' | sort -u
   ```
   次は問題ない: 文書の例（`111122223333`、`o-exampleorg1`、`名前+…@gmail.com`）、Google が公開しているクライアント ID `407408718192`（拒否テストの 4-5）、`git@github.com`、コミットの末尾の `noreply@anthropic.com`。
4. README と docs に「まだ入れていない対策」が残っていないことを見る。あれば、下の「困る記述が見つかったとき」のとおりにする。
5. ブラウザで、PR の本文とコメント、Actions の過去のログを開き、同じ目で見る。困るログは、実行ごと削除する。

**困る記述が見つかったとき**（どの点検でも同じ）: 新しいリポジトリでは直さない（最初のコミットに残る）。**前のリポジトリで直してから**、新しいリポジトリとフォルダーを消し、「1.」からやり直す。

点検がすべて済んだら、前のリポジトリの Settings → General → Danger Zone →「Archive this repository」で、書き込めないようにする。消さない（履歴の控えになる）。

#### 3. public にする

Settings → General → Danger Zone →「Change repository visibility」→ public。

#### 4. 直後の設定をする（終わるまで AI を招待しない）

1. ルールセットを、B-2 の表のとおりに作る。必須のチェックには `lint` と `secrets` を、出どころを「GitHub Actions」にして選ぶ（CI の設定は `.github/workflows/ci.yml`）。
2. マージの方式を、B-2 の 3 と同じくマージコミットだけにする（新しいリポジトリは、3 つともオンで始まる）。
3. Settings → Advanced Security で、「Secret Protection」（secret scanning）と「Push protection」が有効になっているのを見る。
4. Settings → Actions → General で、次のとおりにする。
   - 「Require approval for all external contributors」
   - Workflow permissions は「Read repository contents」
   - 「Allow GitHub Actions to create and approve pull requests」は**オフ**

**確かめる**
- [ ] サインアウトしたブラウザで、`https://github.com/snoozers/aws-platform` が見える。
- [ ] ルールセットが Active で、Bypass list が空。
- [ ] `gh api repos/snoozers/aws-platform --jq '"\(.allow_merge_commit) \(.allow_squash_merge) \(.allow_rebase_merge)"'` が `true false false`。
- [ ] `gh api repos/snoozers/aws-platform/actions/oidc/customization/sub --jq .sub_claim_prefix` の値を控えた（段階 2 で使う。`repo:snoozers@数字/aws-platform@数字` の形のはず）。アプリのリポジトリの値も控えた。

#### 5. AI 用の GitHub アカウントを招待する

Settings → Collaborators から招待し、AI 用の GitHub アカウントで承諾する。

**確かめる**: AI 用の GitHub アカウントで PR を作れるが、マージはできない。

### B-4. 手元の PC から、自分の GitHub の認証を外す

AI が動く PC に自分の認証が残っていると、AI が承認やルールの変更をできてしまう。

1. PC のターミナルで、いまのログインを確かめる。
   ```bash
   gh auth status
   ```
2. 自分のアカウントを外し、AI 用の GitHub アカウントで入り直す。ブラウザが開いたら、**AI 用の GitHub アカウントでサインインしているプロファイル**に URL を貼る。
   ```bash
   gh auth logout --hostname github.com --user snoozers
   gh auth login --hostname github.com --git-protocol https --web --scopes workflow
   gh auth setup-git
   ```
3. キーチェーンアクセスで `github.com` を検索し、自分のアカウントの項目を消す。
4. 自分のアカウントの Settings → SSH and GPG keys で、この PC の鍵を消す。SSH で clone したリポジトリがあれば、先に HTTPS へ向ける（鍵を消すと、push も fetch もできなくなる）。
   ```bash
   git config --global url."https://github.com/".insteadOf "git@github.com:"
   ```
5. 同じ Settings → Applications → Authorized OAuth Apps で「GitHub CLI」を取り消し、Developer settings → Personal access tokens で、この PC に置いたトークンを消す。
6. AI が使うブラウザプロファイルで、GitHub の自分のアカウントからサインアウトする。
7. AI が使う **GitHub の MCP サーバー**の認証を替える。`gh` とは別にトークンを持っていて、残っているとマージや設定の変更ができてしまう。
   - Claude Code で `/mcp` を開き、GitHub のサーバーを確かめ、**外す**（`claude mcp remove github -s user`）。同じことは `gh` でできる。要るときだけ、AI 用の GitHub アカウントのトークンに替える。claude.ai のコネクタとプラグインの分も見る。
   - 古いトークンは、自分のアカウントの Developer settings で取り消す（手順 5）。どれが使われているか分からなければ、**この PC 用のトークンをすべて取り消す**のが確実。
   - シェルの設定で `GH_TOKEN` や `GITHUB_TOKEN` を入れていれば、消す。
8. **コミットの作者は自分のままにする。** 認証（push と PR の作成をする人）を AI 用に替えても、作者は別の設定なので変わらない。自分の noreply のアドレス（GitHub の Settings → Emails に書かれている）を入れる。
   ```bash
   git config --global user.name snoozers
   git config --global user.email '<数字>+snoozers@users.noreply.github.com'
   ```
   コミットは必ず `git commit` で作る。GitHub の API や MCP でファイルを直接書き換えると、作者が AI 用の GitHub アカウントになる見込み【未検証】（文書で確かめていない）。
9. AI が Issue の管理に使う非公開リポジトリがあれば、そこにも AI 用の GitHub アカウントを招待する（しないと、AI が Issue を読めなくなる）。

**確かめる**
```bash
gh api user --jq .login                       # AI 用の GitHub アカウント名
gh api repos/snoozers/lazy-home --jq .permissions.admin   # false
ssh -T git@github.com                         # 自分のアカウント名が出ない
env | cut -d= -f1 | grep -E '^(GH|GITHUB)_'   # トークンの変数が出ない（値は表示しない）
```

コミットの作者は、AI が作業するリポジトリの**それぞれの clone の中**で確かめる（リポジトリごとの設定や環境変数が優先されるため）。
```bash
git var GIT_AUTHOR_IDENT      # snoozers <数字+snoozers@users.noreply.github.com>
git var GIT_COMMITTER_IDENT   # 同じ
```
違う値が出たら、その clone の中で、手順 8 の 2 行を `--global` を**付けずに**打つ。それでも違えば、シェルの設定にある `GIT_AUTHOR_…`・`GIT_COMMITTER_…` の環境変数を消す。

Claude Code を開き直し、「GitHub の MCP で `get_me` を呼んで、アカウント名を教えて」と頼む。AI 用の GitHub アカウント名か、MCP がないという答えなら合格。

### B-5. クラウドの Claude Code の身元を確かめる

クラウドの Claude Code は、claude.ai につないだ GitHub アカウントの権限で動く。PR の作成者は、つないだアカウントになる。コミットの作者は、何もしないと `Claude` になる（どちらも 2026-12 に確認。文書には書かれていない）。

1. claude.ai の Customize → Connectors で GitHub を**切断**する。
2. ブラウザで GitHub に **AI 用の GitHub アカウント**でサインインした状態で、claude.ai/code から GitHub をつなぎ直す。
3. Claude の GitHub App を自分のアカウントに入れている場合は、対象のリポジトリが必要なものだけになっているかを見る（Settings → Applications → Installed GitHub Apps）。
4. クラウドの環境の「Environment variables」に、コミットの作者を入れる。`GIT_COMMITTER_…` は入れない（コミッターが `Claude` のままなら、GitHub の「Verified」の署名が付く）。
   ```
   GIT_AUTHOR_NAME=snoozers
   GIT_AUTHOR_EMAIL=<数字>+snoozers@users.noreply.github.com
   ```
5. **新しい**クラウドのセッションで、アプリのリポジトリに 1 行だけ変える PR を作らせる。
6. PR のコミットの作者を見る。
   ```bash
   gh api repos/snoozers/lazy-home/pulls/<PR番号>/commits --jq '.[] | "\(.sha[0:7]) \(.commit.author.email) \(.author.login)"'
   ```

**確かめる**: PR の作成者と、コミットを push した人が、AI 用の GitHub アカウントか bot になっている。コミットの作者は `snoozers` の noreply になっている。

違ったとき:

- **コミットの作者だけが違う**: 手順 4 の環境変数と、そのあとに新しいセッションで試したかを確かめる。それでも変わらなければ、クラウドのコミットは自分の成果として数えられないと記録し、使い続けるかを決める。
- **PR の作成者か push した人が、自分のアカウントになっている**: クラウドの Claude に自分の権限が渡っている。GitHub を切断したままにし、クラウドからの PR は使わずに相談する。

### B-6. マージできないことを確かめる

B-5 の PR（なければ AI 用の GitHub アカウントで作った PR）で試す。**コミットの作者が `snoozers`、PR の作成と push が AI 用の GitHub アカウント**のものを使う（普段と同じ形）。

1. **必須のチェックがすべて緑になるまで待つ**（チェック待ちでもマージは止まるので、試験にならない）。AI 用の GitHub アカウントで PR を開き、マージできない理由が「コードオーナーの承認がない」ことだけなのを見る。
2. Actions の bot の承認ではマージできないことを見る。ルールセットの「Require review from Code Owners」がオンで、CODEOWNERS に自分しかいなければよい。bot が作った PR があれば、AI 用の GitHub アカウントで Approve し、それでもマージできないことも見る。
3. PC で、API からもマージできないことを見る。
   ```bash
   gh pr merge <PR番号> --repo snoozers/lazy-home --merge          # 失敗する
   gh pr merge <PR番号> --repo snoozers/lazy-home --merge --admin  # 失敗する
   ```
4. 監査用のロールを AI のブランチから使えないことを見る。監査は `security.yml` の `aws-audit` ジョブ。AI のブランチから手動で実行し、**このジョブが environment `security-audit` のブランチの制限で止まった**ことを見る（ほかのジョブの失敗と取り違えない）。
   ```bash
   gh workflow run security.yml --repo snoozers/lazy-home --ref <AIのブランチ>
   gh run list --repo snoozers/lazy-home --workflow security.yml --limit 3
   gh run view <実行の ID> --repo snoozers/lazy-home
   ```
5. **必ず行う**: 自分のアカウント（人用のプロファイルか iPhone）で Approve すると、マージできるようになることを見る。これで、止めていたのが承認だけだったと分かる。コミットの作者が自分でも、承認は数えられる（2026-12 に確認）。数えられなければ、マージせずに記録して相談する。
6. マージのボタンが「Create a merge commit」だけなのを見る。
7. 試しの PR はマージせずに閉じる。最初の本物の PR をマージしたら、1 日あとに自分のプロフィールのグラフで、コミットが数えられているのを見る（条件は、このページの最後の「参考」）。

**確かめる**
- [ ] AI 用の GitHub アカウントだけではマージできない。
- [ ] bot の承認でもマージできない（手順 2）。
- [ ] 監査用のロールは、AI のブランチからは使えない。
- [ ] 作者が `snoozers` のコミットを含む PR を、`snoozers` が承認してマージできる状態になる。

---

## 終わりの条件

- [ ] `ai-agent` は、どの AWS アカウントにも入れない。
- [ ] AI 用の GitHub アカウントと Actions の bot が承認しても、アプリの PR をマージできない。
- [ ] 監査用のロールは、AI のブランチから使えない。
- [ ] 手元の PC と、AI が使うブラウザに、AWS のルート・`owner`・自分の GitHub の認証が残っていない。
- [ ] 人のアカウントすべてに MFA があり、AI の PC から使えるパスキーや認証コードがない。電話・SMS・iPhone ミラーリングも、その PC につながらない。
- [ ] 人用のプロファイルで、GitHub と AWS のポータル、ルートか IAM ユーザーで入ったコンソールからサインアウトしている。PC の CLI に残った本番の認証情報を、「手元の CLI の決まり」のコマンドで消した。
- [ ] コミットの作者が `snoozers` の noreply で、マージの方式がマージコミットだけになっている。
- [ ] このリポジトリが public で、直後の設定がすべて済んでいる。

## このあと、ずっと行うこと

### PR を承認するとき

- **緑のチェックだけで承認しない。** push できる身元なら、自分のブランチのワークフローを書き換えて、同じ名前のチェックを緑にできる。最後の守りは、人が差分を見ること。
- `.github/` の変更があれば、必ず中身を見る。

### 月に 1 回の点検

次の記録を**画面で**見て、覚えのないサインインがないかを確かめる。知らせのメールは、消されることもある前提で頼りきらない。覚えのない回復の申請のメールが来たら、月の点検を待たずに、すぐ自分のアカウントを確かめる。

- **GitHub**: Settings → Security log。
- **AWS のルート**: 管理アカウントと本番の**それぞれ**で、CloudTrail →「イベント履歴」を開き、イベント名 `ConsoleLogin` で絞る。履歴はリージョンごとにしか出ないので、右上のリージョンを `us-east-1`・`us-east-2`・`us-west-2` に**順に切り替えて**見る（ルートのサインインは、東京には出ない。[AWS の文書](https://docs.aws.amazon.com/awscloudtrail/latest/userguide/cloudtrail-event-reference-aws-console-sign-in-events.html)）。
- **本番の IAM ユーザー**（あれば）: 本番のイベント履歴で、同じ `ConsoleLogin` を見る。記録される場所は入り方で変わるので、`us-east-1`・`us-east-2`・`eu-north-1`・`ap-southeast-2`・東京を順に見る。
- **`owner`**: 管理アカウントの東京のイベント履歴で、イベント名 `UserAuthentication` を見る。

## 困ったとき

| 起きたこと | すること |
|---|---|
| 自分が作った PR をマージできない | 正しい動き。同じ変更を AI 用の GitHub アカウントから出し直す |
| 急ぎでどうしても自分の変更を入れたい | 人用のプロファイルでルールセットを Disabled にし、マージしたら**すぐ** Active に戻す。戻したことを画面で確かめる |
| 古い PR に「Update branch」が要る | **AI 用の GitHub アカウント**で行う（AI に頼む）。自分が押すと、最後に push したのが自分になり、承認が数えられなくなる見込み【未検証】（文書に書かれていない） |
| パスキーの入った端末をなくした（`owner`） | 予備のセキュリティキーで入る。それもなければ、ルートでサインインし、Identity Center でそのユーザーの MFA を消して登録し直す |
| 同上（AWS のルート） | 予備のセキュリティキーで入る。それもなければ、登録メールの確認と電話で回復する（電話番号を使える状態に保つ） |
| 同上（自分の GitHub） | 予備のセキュリティキーか、紙の回復用のコードで入る |
| sandbox を違う名前・メールで作ってしまった | 段階 2 の取り込みは、実際の名前・メールに合わせれば進む。作り直さなくてよい |

## 参考: コントリビューションに数えられる条件

GitHub の文書（[プロフィールの貢献](https://docs.github.com/en/account-and-profile/reference/profile-contributions-reference)）によると、コミットは次をすべて満たすと、作者の貢献として数えられる。

- 作者のメールが、自分のアカウントのもの（noreply でもよい）。
- フォークではないリポジトリの、**既定ブランチ**（か `gh-pages`）に入っている。PR の間は数えられず、マージされると数えられる。
- 自分がそのリポジトリの collaborator であるなど。持ち主なら満たす。

反映に最長 24 時間かかる。private のリポジトリの分は、プロフィールで公開する設定にしたときだけ、ほかの人にも数だけが見える。PR の作成は AI 用の GitHub アカウントの貢献になる。
