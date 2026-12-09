*This project has been created as part of the 42 curriculum by omito.*

# Born2beRoot

## Description
仮想マシンの構築とOSの設定、安全に運用するための基礎的なセットアップを学ぶプロジェクトです。

## Instructions
1. VMを開く。
2. スナップショットを取る。signature.txtとBorn2beRoot.vdiのハッシュ値が変わってしまうため。
3. Born2beRootを起動
4. 起動時に暗号化パスフレーズ → ユーザーomitoでログイン

## Project description
### オペレーションシステムの選択理由
本プロジェクトではDebianを選択した。
| os | 長所 | 短所 |
| --- | --- | --- |
| Debian | 十分に検証されてアップデートされるので安定性がある。<BS>パッケージの種類が多い。 | 最新版のソフトや機能の追加が遅い |
| Rocky | 約10年間の長期サポート| パッケージの種類が少ない。|

### セットアップ上の主な設計上の選択

#### パーティション構成
パーティションを分けることで、データ管理がしやすくなる。（logディレクトリの容量が溢れても、他のパーティションに影響が及ばない）
```bash
# lsblk
sda  30G                         ←ディスク全体
├─sda1   476M  /boot             ←暗号化しないパーティション
├─sda2   1K                      ←拡張パーティション（入れ物）
└─sda5   29.5G                   ←論理パーティション
  └─sda5_crypt   crypt           ←暗号化を解いた状態
    ├─LVMGroup-root  /           ←LVMで切り分けた領域
    ├─LVMGroup-swap  [SWAP]
    ├─LVMGroup-home  /home
    ├─LVMGroup-var   /var
    ├─LVMGroup-srv   /srv
    ├─LVMGroup-tmp   /tmp
    └─LVMGroup-var--log /var/log

```
/boot ... 
#### セキュリティーポリシー
- パスワードの期限: 30日で期限切れ、変更後2日は再変更不可、7日前から警告。
- パスワードの強さ: 10文字以上、大文字・小文字・数字を各1つ以上、同じ文字の連続は3つまで、ユーザー名を含まない、前のパスワードと7文字以上違う、
- rootにも同じルールを適用。(「、前のパスワードと7文字以上違う」は含まない)
- sudo: パスワード入力は3回まで、間違えたら独自メッセージ、コマンドの入出力を /var/log/sudo に記録。
- SSH: ポート4242、rootでのログイン禁止。
- UFW: 4242だけ許可。ボーナスで80も許可。
- AppArmor: 起動時から有効。
#### ユーザー管理
- ユーザーomitoをsudoとuser42のグループに入れた。
- rootで直接作業せず、普段は一般ユーザーで作業して、必要なときだけsudoを使う方針にした。
- login.defs の設定はこれから作るユーザーにしか効かないので、既存のomitoとrootには chage で設定した。
- ポリシーを決めたあと、rootを含む全員のパスワードを変更した。
#### インストールしたサービス
- 必須部分: OpenSSH server、UFW、sudo、libpam-pwquality、cron（monitoring.sh用）。
- ボーナス: lighttpd、MariaDB、PHP（php-cgi、php-mysql）、WordPress、fail2ban。

#### 各種比較
##### Debian vs Rocky Linux
Debianは汎用的に使えてrockyは主に商用。
##### AppArmor vs SELinux
どちらもアクセス権限を指定するためのアーキテクチャで、ファイルパスで権限設定するのがAppArmor。プロセスとファイルに貼られたラベルという情報とポリシーを元に権限を検証するのがSElinux。
##### UFW vs firewalld
ファイヤーウォールとは？... 予め許可する通信（ip、port番号）を決めておいて、許可されてない通信は遮断するシステム。<br>
外部からの通信は基本遮断して、必要なポートだけ開けるというセキュリティの基本的な考え方にもっとった構築ができる。<br>
UFW... Debian系のosに向いている。許可、拒否のルールをシンプルに書ける。<br>
firewalld...RockyなどのRHEL系に向いてる。ネットワークの信頼度ごとに「ゾーン（public、dmz、dropなど）」を分け、そこにインターフェースや送信元、サービスを割り当てて管理。細かく設定できる。
##### VirtualBox vs UTM
VirtualBox... Windows・Mac・Linuxで使えるマルチプラットフォームの定番仮想化ソフト。特にx86系(32bit版のCPU)のpcに強い。<br>
UTM... Apple製品（Mac / iPad / iPhone）専用の仮想化ソフト。

## 課題で設定したこと
### 1.スナップショットを取る
1. シャットダウン
```bash
su -
poweroff
```
2. VirtualBox のメイン画面で、左の Born2beRoot の右側にある ≡（メニュ-)→ スナップショット を選ぶ。
3. 作成を押し、名前を after-install などにして OK
4. 起動 を押して、暗号化のパスフレーズを入力し、`omito` でログイン

### 2.sudoを入れて、ユーザーをグループにいれる
```bash
su -
apt update
apt install sudo
groupadd user42
usermod -aG sudo,user42 ユーザー名
exit
#グループに追加できたか確認
exit
ユーザーログアウト→再度ログイン
groups
sudo whoami
```

### 3.SSHをポート4242にして、rootでのログインを禁止にする
1. **/etc/ssh/sshd_config**をvimで開く
2. '#port 22'を'Port 4242'に編集
3. '#PermitRootLogin prohibit-password'を'PermitRootLogin no'

### 4. UFWで4242だけ開ける
```bash
# ufwインストール、ルールの適応
sudo apt install ufw
sudo ufw allow 4242
sudo ufw enable
sudo ufw status verbose
```

### 5.PC の 4242 番に来た通信を VM の 4242 番に転送する設定をする
1. VM ウィンドウのメニューで「仮想マシン」→「設定」→「ネットワーク」→「アダプター 1」を開く
2. 「高度」を開いて「ポートフォワーディング」を押す
3. 右側の ＋ を押して、設定
   - プロトコル：TCP
   - ホストポート：4242
   - ゲストポート：4242
   - IP の欄は空欄のまま
4. OK を押す

### 6.校舎の PC のターミナルから接続する
```bash
#ホスト側で実行しよう
ssh omito@localhost -p 4242
```

### 7. パスワードポリシー設定

#### 期限関連の設定方法
1. 設定ファイルを開く
```bash
sudo vim /etc/login.defs
```
2. - PASS_MAX_DAYS 99999 → 30（30日で期限切れ）
- PASS_MIN_DAYS 0 → 2（変更してから2日間は、再変更できない）
- PASS_WARN_AGE 7 → 7のまま（期限の7日前から警告を出す）

#### パスワードの内容の設定方法
1. パスワード変更時のポリシーチェックツールの追加
```bash
sudo apt install libpam-pwquality
```

2. 設定ファイルを開く
```bash
sudo vim /etc/security/pwquality.conf
```
3. 条件を適応させる
- 10文字以上 → minlen = 10
- 大文字を1つ以上含む → ucredit = -1
- 小文字を1つ以上含む → lcredit = -1
- 数字を1つ以上含む → dcredit = -1
- 同じ文字を4つ以上続けない → maxrepeat = 3
- ユーザー名を含まない → usercheck = 1
- 前のパスワードと7文字以上違う → difok = 7
- root も同じルールに従う → enforce_for_root

#### 現在のパスワードにも期限を適応させる方法
login.defs の設定は、これから作るユーザーにしか効かないので、今いるomitoとrootには、chage コマンドで個別に設定
```bash
sudo chage -M 30 -m 2 -W 7 omito
sudo chage -M 30 -m 2 -W 7 root
sudo chage -l omito
sudo chage -l root
#-M は最大日数、-m は最小日数、-W は警告日数
```
#### パスワードを変える
```bash
#userのパスワード変更
passwd
#rootのパスワード変更
sudo passwd root
```

### sudoのルール設定
visudo ... LinuxやUNIX系OSでsudoの設定ファイル（/etc/sudoers）を安全に編集するための専用コマンド
- パスワードの入力は3回まで → passwd_tries=3
- 間違えたときに独自のメッセージを出す → badpass_message="エラーメッセージ"
- 実行したコマンドを記録する → logfile="/var/log/sudo/sudo.log"
- 入力と出力の両方を記録する → log_input,log_output
- 記録の保存先 → iolog_dir="/var/log/sudo"
- TTY モード → requiretty
  - 「本物のターミナルからしか sudo を使えない」という意味
- sudo が使うコマンドの場所を制限する → secure_path=課題の例のパス


### AppArmor の確認
```bash
sudo aa-status | head -n 3
systemctl is-enabled apparmor
```

## このブロジェクトで学習した用語
##### 仮想マシン
物理コンピューター上に、ソフトウェアで作った「仮想的なコンピュータ」メリットは実質的に複数のコンピュータを1台で運用できるのでコスト◎。
##### VirtualBox
パソコンの中に「仮想のpc」を作り、別のosを動かせる仮想化ソフトウェア。
##### os(オペレーションシステム)
ハードウェアとソフトウェアの間を取り持つ、人間が動作可能な管理、制御システム。
##### 仮想ディスク
仮想マシンのデータを保存するために、ホスト側のストレージ上に確保される記憶領域。
##### シグネチャ
提出時の状態と今のVMの状態が変化していないことの証明として使う。
##### スナップショット
特定の時点における仮想マシンの状態（ディスクデータや設定、必要に応じてメモリや電源状態）を保存し、後からその状態に素早く戻せる機能。

---
##### ディストリビューション
カーネル（ハードウェアの制御やファイル管理等のos部分の中核）とコマンドやライブラリ、GUI、アプリなどを組み合わせてすぐ使える形にまとめたOS製品（配布パッケージ）
##### Debian
Linuxディストリビューションの一つ。ubuntuの派生元。コミュニティーベース(特定の一社ではなく、世界中の技術者やユーザーが主導して開発、運営する)
##### Rocky
エンタープライス向けのlinuxディストリビューション。商用なのに無償。

---
##### パーティション
一つの物理ディスク（HDD,SDDなど）を論理的に区切り、あたかも複数の物理ディスクがあるかように扱えるようにする仕組み。
##### LVM(論理ボリュームマネージャ)
複数の物理ディスクやパーティションの上にLVMを乗っけることで、後から分割した容量を変えたりできる、ディスク管理機能。一旦物理ポリュームを一つのボリュームグループに統合して、そこから柔軟に仮想的なパーティションを切り出すという仕組み。

---
##### SELinux (Security-Enhanced Linux)
システムにアクセスできるユーザーを管理者がよりきめ細かく制御するためのlinuxカーネルに組みこまれているアーキテクチャ。「ラベル」という情報をプロセスとファイルそれぞれ持っていいて、ラベルの組み合わせがポリシーに反していなかったら実行できる。

##### AppArmor
アクセスできるユーザを管理者が制御するためのlinuxカーネルに組み込まれている機能。ファイルの「パス」のもとに権限を決める。

---
##### SSH
ネットワークを経由して別のpcを操作するための通信プロトコル

##### UFW（Uncomplicated Firewall）
簡単に設定、管理できるファイヤーウォール（設定したルールに基づいてネットワークの出入りする通信を監視して、許可されていない通信や不正アクセスを遮断する）

##### sudo
「許可されたユーザーが、パスワードで本人確認したうえで、一時的に root としてコマンドを1つ実行する」仕組み

##### TTYモード
TTY（端末）とは、人間がキーボードで入力して画面で結果を見るための窓口のこと。ssh でログインして起動したシェルなどが今回該当

##### secure_path
sudo でコマンドを実行するとき、ユーザーのパスを使わず、ここに書いたディレクトリだけからコマンドを探すようにする。

##### プロセッサ
cpu,gpuなどの演算、制御処理が可能な装置

##### RAM(Random access Memory)
一時的にデータを保存するメモリ

---
##### apt
パッケージ管理システム（ソフトウェアのインストール、更新、削除、依存関係の解決を簡単に行える）。デフォルトでインストールされている。コマンドラインで操作。
##### aptitude
パッケージ管理システム。インストールする必要がある。対話型モード（CUI）もある。依存関係の解決案の提示を対話的にしてくれるので、複雑な依存関係の解決に便利。

---
##### NAT
自宅や社内などのLANで使われる「プライベートIPアドレス」と、インターネット上で使われる「グローバルIPアドレス」をルーターなどで変換しながら通信する仕組み（接続方法)
## Resources

### 参考資料

- [課題pdf](https://cdn.intra.42.fr/pdf/pdf/197915/en.subject.pdf)
- [第3回　ストレージを柔軟に管理する（LVMの導入)](https://shell-mag.com/3rd_linuxoperations/)
- [5分で理解するfail2ban](https://qiita.com/Brutus/items/28f4dc2054ad7de54e73)
- [Nani翻訳](https://nani.now/ja)

### AIの使用について
使用ツール　：　Claude（Anthropic）

使用箇所　：　概念理解に使用しました。

使用していない箇所　：　ソースコードは自分で実装、理解しました。
