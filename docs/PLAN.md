# AmpLab 作業計画と決定事項（引き継ぎ用）

最初のクラウドセッションで合意した計画と、作業を始める前に決めた内容です。次のセッションはこのファイルと、最初の依頼文（アップロードされた claude-code-prompt.md）を読んでから続けてください。

## 状況

計画は了承済み。GitHub の作業ブランチ `claude/vibrant-curie-4hxfoc` への push も了承済み。
作成済みは `.gitignore`、ルートの `CMakeLists.txt`、`cmake/Dependencies.cmake` だけで、`core/` 以下はまだ書いていない（今の状態では configure が通らない）。
Windows PC への winget でのインストールは未実施（了承を得てから行う）。

## 構成

```
CMakeLists.txt            AMPLAB_BUILD_TESTS / AMPLAB_BUILD_AMPCLI / AMPLAB_BUILD_DESKTOP / AMPLAB_ASIO_SDK_DIR
cmake/Dependencies.cmake  FetchContent とバージョン固定
core/include/amplab/      公開ヘッダ
core/src/                 engine, amp, tonestack, nam, convolution, loudness, eq, limiter, io
tools/ampcli/
apps/desktop/             JUCE 単体アプリ（WASAPI、ASIO は SDK パスを渡したときだけ）
tests/                    Catch2
assets/models, assets/irs, assets/backing   中身は .gitignore で除外
```

## 依存ライブラリ（固定済み）

| ライブラリ | ライセンス | 固定 |
|---|---|---|
| NeuralAmpModelerCore | MIT | v0.6.2 = c52bc01c510fefeb466b674a6f4441719f690177。nlohmann/json を同梱 |
| Eigen | MPL-2.0 | bc3b39870ecb690a623a3f49149a358b95c5781d（NAM が submodule で固定しているもの）。gitlab の tar.gz、SHA256 5f6557d1… |
| FFTConvolver | MIT | f2cdeb04c42141d2caec19ca4f137398b2a76b85。メモリ確保は init だけ |
| dr_wav（dr_libs） | パブリックドメイン / MIT-0 | wav-0.14.6 = 35b5c392cc15456736c440a68dbe073178bbffe0 |
| Catch2 | BSL-1.0 | v3.16.1 = 5010924c4d8e912e64fd64a11819eecacf572c06 |
| JUCE | AGPLv3 / 商用（JUCE 9 EULA） | 9.0.7 = ae9ad0d7bc5f7a96d11c69b23c1560132aadb99a |
| ASIO SDK | Steinberg 独自 | リポジトリに入れない。AMPLAB_ASIO_SDK_DIR で渡す |

NAM の CMakeLists は使わず、`NAM/*.cpp` と `NAM/*/*.cpp` を core 側で静的ライブラリにする（`NAM_SAMPLE_FLOAT` を定義）。
NAM リポジトリの `example_models/wavenet.nam`（MIT）をテスト用モデルに使える。メタデータに input_level_dbu 18.3、loudness -20.0、sample_rate 48000 がある。

## NAM の API で押さえること

- `nam::get_dsp(path)` で読み込み、`Reset(sampleRate, maxBufferSize)` はメモリを確保するのでオーディオスレッドの外で呼ぶ（既定で prewarm もする）。
- `process(float** in, float** out, int n)`。
- `GetExpectedSampleRate()`、`SupportsArbitrarySampleRate()`。対応しないモデルはエンジンのサンプルレートと一致しなければ読み込みを断る。ampcli は入力 wav をオフラインでリサンプルする。
- `HasInputLevel()/GetInputLevel()`：0 dBFS ピークの 1 kHz 正弦波が何 dBu RMS か。入力校正もこれと同じ定義にする。校正ゲイン = 校正値 − モデルの input_level_dbu（モデルに値がなければ 0 dB）。
- `HasLoudness()/GetLoudness()`：出力の正規化に使う。

## 信号の流れ

入力 → 入力校正 → トーン補正（録音時のつまみとの差分） → Volume（前段ゲイン） → NAM → DC カット → 出力正規化 → キャビネット IR → 部屋 IR（枠） → 聴感補正（オンオフの枠、今は素通し） → 伴奏とミックス → 安全用リミッター。
各段の出口でピークと RMS を測り atomic で外に出す（Input, Calibrated, Amp, Cabinet, Room, Compensation, Backing, Output）。
トーン補正を NAM の前に置くのは、Twin ではトーン回路が 1 段目（ほぼ歪まない）の後、Volume と 2 段目の前にあるため。機種定義で前後を選べるようにする。

## リアルタイム処理

- モデル、IR、伴奏の差し替えは、オーディオスレッドの外で組み立てた物を単一スロットの atomic ポインタで渡し、古い物は「ごみ箱」スロット経由で UI 側が解放する。
- 処理の入口で FTZ/DAZ を立てる（x86 は MXCSR、arm64 は FPCR）。
- `amplab::rt::ScopedRealtimeSection` で thread_local の印を立て、テストでは operator new を差し替えてオーディオスレッド内の確保を検出する。
- つまみはサンプルごとに平滑化し、トーンの係数はサンプル数を数えて 32 サンプルごとに再計算する（ブロックサイズに依存しない）。

## トーン回路（Fender TMB）

Yeh & Smith（DAFx 2006）の 3 次伝達関数。b0 = 0（直流で零点）。t, m, l はポットのつまみ位置をテーパーで抵抗の割合に直した値（0..1）。

```
b1 = t*C1*R1 + m*C3*R3 + l*(C1*R2 + C2*R2) + (C1*R3 + C2*R3)
b2 = t*(C1*C2*R1*R4 + C1*C3*R1*R4) - m*m*(C1*C3*R3*R3 + C2*C3*R3*R3)
   + m*(C1*C3*R1*R3 + C1*C3*R3*R3 + C2*C3*R3*R3)
   + l*(C1*C2*R1*R2 + C1*C2*R2*R4 + C1*C3*R2*R4)
   + l*m*(C1*C3*R2*R3 + C2*C3*R2*R3)
   + (C1*C2*R1*R3 + C1*C2*R3*R4 + C1*C3*R3*R4)
b3 = l*m*(C1*C2*C3*R1*R2*R3 + C1*C2*C3*R2*R3*R4)
   - m*m*(C1*C2*C3*R1*R3*R3 + C1*C2*C3*R3*R3*R4)
   + m*(C1*C2*C3*R1*R3*R3 + C1*C2*C3*R3*R3*R4)
   + t*C1*C2*C3*R1*R3*R4 - t*m*C1*C2*C3*R1*R3*R4
   + t*l*C1*C2*C3*R1*R2*R4
a0 = 1
a1 = (C1*R1 + C1*R3 + C2*R3 + C2*R4 + C3*R4) + m*C3*R3 + l*(C1*R2 + C2*R2)
a2 = m*(C1*C3*R1*R3 - C2*C3*R3*R4 + C1*C3*R3*R3 + C2*C3*R3*R3)
   + l*m*(C1*C3*R2*R3 + C2*C3*R2*R3)
   - m*m*(C1*C3*R3*R3 + C2*C3*R3*R3)
   + l*(C1*C2*R2*R4 + C1*C2*R1*R2 + C1*C3*R2*R4 + C2*C3*R2*R4)
   + (C1*C2*R1*R4 + C1*C3*R1*R4 + C1*C2*R3*R4 + C1*C2*R1*R3 + C1*C3*R3*R4 + C2*C3*R3*R4)
a3 = l*m*(C1*C2*C3*R1*R2*R3 + C1*C2*C3*R2*R3*R4)
   - m*m*(C1*C2*C3*R1*R3*R3 + C1*C2*C3*R3*R3*R4)
   + m*(C1*C2*C3*R3*R3*R4 + C1*C2*C3*R1*R3*R3 - C1*C2*C3*R1*R3*R4)
   + l*C1*C2*C3*R1*R2*R4
   + C1*C2*C3*R1*R3*R4
```

回路の接続（テストで節点解析を組み、上の式と一致するか独立に確かめる）：
Vin–C1–N2、Vin–R4–N1、N1–C2–N3、N1–C3–N4、N2–(1−t)R1–Vo、Vo–t·R1–N3、N3–l·R2–N4、N4–m·R3–GND。出力は無負荷。
R1 トレブルポット、R2 ベースポット、R3 ミドルポット、R4 スロープ抵抗、C1 トレブル、C2 ベース、C3 ミドル。

Twin Reverb AB763（回路図で要確認）：C1 250 pF、C2 0.1 µF、C3 0.047 µF、R4 100 kΩ、R1 250 kΩ A、R2 250 kΩ A、R3 10 kΩ（カーブ要確認）。Volume 1 MΩ A。
Deluxe Reverb はミドルポットがなく 6.8 kΩ 固定（m = 1、R3 = 6.8 kΩ）。

録音時のつまみとの差分 H_cur/H_cap は、分子の s を打ち消してから 2 つの安定な区間に分ける。
区間 A = (b1+b2 s+b3 s²)_cur / (b1+b2 s+b3 s²)_cap（係数がすべて正なので零点は左半面）、区間 B = A_cap(s) / A_cur(s)。それぞれ双一次変換し、倍精度の転置直接形 II で処理する。つまみが録音時と同じなら厳密に素通しになる。

つまみの目盛り：Twin・Deluxe は 1〜10（1 が左いっぱい、回転 = (v−1)/9）、JC-120・AC30 は 0〜10。
A カーブ：f(r) = (81^r − 1)/80（回転 50 % で 10 %）。B カーブ：f(r) = r。

テスト：(1) 式と節点解析が一致、(2) デジタルの特性が「周波数を双一次変換でゆがめた点」のアナログ特性と一致し、ゆがめない点でも 20 Hz〜5 kHz で 0.5 dB 以内、(3) 差分フィルタがアナログの比と一致、(4) テーパーの値。

## Volume

今回は「モデル前段のゲイン」方式。ゲイン[dB] = 20·log10(A(rot(V))) − 20·log10(A(rot(V_cap)))（下限 −60 dB）。VolumeStrategy として差し替え可能にし、Volume 違いの複数モデルの補間を後で足せるようにする。
録音時のつまみ位置はモデルの横に置く `xxx.amplab.json`（例：{"amp":"twin","capture":{"volume":4,"treble":6,"middle":5,"bass":5}}）で与える。

## レベルの基準（仮の値、実機と聴き比べて調整）

- 伴奏：BS.1770 の積分ラウドネスを測り −20 LUFS にそろえる。ゲインは再生時に掛けるだけで、伴奏の波形は変えない。
- アンプ出力：−20 dB − モデルの loudness + 機種ごとの相対音量（Twin を 0 dB）。
- IR：エネルギーを 1 に正規化。IR と伴奏はサンプルレートが違えばオフラインでリサンプル（窓付き sinc）。

## リミッター

遅延なし。サンプルのピークが 0 dBFS（1.0）を超えたときだけ瞬時にゲインを下げ、50 ms で戻す。ゲインが 1 のときは掛け算をしない（0 dBFS 未満では厳密に素通し）。作動の開始ごとに回数を数える。

## テスト（最低限）

バイパスで入出力一致、ブロックサイズ 64/128/256/511 で出力一致（NAM と FFT の丸めのため許容差 1e-5 程度）、正弦波で NaN とデノーマルなし、入力校正どおりのレベル変化、トーン回路の特性、ギター無音で伴奏がゲイン以外変わらない、0 dBFS 未満でリミッターが働かない、オーディオスレッドでのメモリ確保なし。

## Windows で入れるもの（了承を得てから）

```
winget install --id Microsoft.VisualStudio.2022.BuildTools --override "--quiet --wait --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended"
winget install --id Kitware.CMake
winget install --id Git.Git
winget install --id Ninja-build.Ninja
```
