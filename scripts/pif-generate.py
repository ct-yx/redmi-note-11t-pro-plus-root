#!/usr/bin/env python3
"""在 Mac 上生成 PlayIntegrityFork 的 pif.prop（绕开手机端 wget 超时）。

复刻模块自带 autopif4.sh 的逻辑：
  1. 抓 developer.android.com/about/versions 找最新版本页
  2. 解析该版本的下载页，得到 Pixel Beta 机型表
  3. 取 flash.android.com 的 API key，调构建 API 拿 canary 版本号
  4. 抓 source.android.com 的 Pixel 公告匹配安全补丁等级
  5. 输出 pif.prop

用法: python3 scripts/pif-generate.py [--device komodo] [--out pif.prop]
"""
import argparse, json, re, subprocess, sys

UA = 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Safari/537.36'
FIRST_API = {'bluejay': 32, 'panther': 33, 'cheetah': 33, 'lynx': 33, 'felix': 33,
             'tangorpro': 33, 'shiba': 34, 'husky': 34, 'akita': 34, 'tokay': 34,
             'caiman': 34, 'komodo': 34, 'comet': 34, 'tegu': 35, 'stallion': 35}


def get(url, out=None, referer=None, timeout=40):
    cmd = ['curl', '-sL', '-m', str(timeout), '-A', UA, '-w', '%{http_code}']
    if referer:
        cmd += ['-H', 'Referer: ' + referer]
    if out:
        cmd += ['-o', out]
    r = subprocess.run(cmd + [url], capture_output=True, text=True)
    return r.stdout.strip()


def text(path):
    return open(path, encoding='utf-8', errors='replace').read()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--device', default='komodo', help='Pixel 代号，默认 komodo (Pixel 9 Pro XL)')
    ap.add_argument('--out', default='pif.prop')
    a = ap.parse_args()

    if get('https://developer.android.com/about/versions', 'v.html') != '200':
        sys.exit('抓取版本页失败')
    cands = sorted(set(re.findall(r'href="(/about/versions/[0-9]{2})"', text('v.html'))), reverse=True)
    latest = cands[0]
    print('最新版本页:', latest)

    get('https://developer.android.com' + latest + '/download', 'fi.html')
    rows = re.findall(r'<tr id="([^"]+)">.*?<td[^>]*>([^<]*)</td>', text('fi.html'), re.S)
    models = dict(rows)
    if a.device not in models:
        sys.exit(f'{a.device} 不在当前 Beta 机型表: {list(models)[:8]}...')
    print('机型:', models[a.device])

    get('https://flash.android.com/', 'flash.html')
    key = re.search(r'AIza[0-9A-Za-z_-]{30,}', text('flash.html'))
    if not key:
        sys.exit('拿不到 Flash Tool API key')
    url = f'https://content-flashstation-pa.googleapis.com/v1/builds?product={a.device}_beta&key={key.group(0)}'
    if get(url, 'builds.json', referer='https://flash.android.com') != '200':
        sys.exit('构建 API 调用失败')
    builds = json.loads(text('builds.json'))['flashstationBuild']
    canary = [b for b in builds if (b.get('previewMetadata') or {}).get('canary')]
    canary.sort(key=lambda b: int(b['buildId']))
    b = canary[-1]
    build_id, build_no = b['buildId'], b['releaseCandidateName']
    print('canary:', build_no, build_id)

    # 原脚本的做法：取 previewMetadata.id（如 canary-202612）截成 2026-12，再去公告页匹配该月的补丁等级
    canary_id = (b.get('previewMetadata') or {}).get('id', '')
    m = re.search(r'canary-(\d{4})(\d{2})', canary_id)
    month = f'{m.group(1)}-{m.group(2)}' if m else None
    get('https://source.android.com/docs/security/bulletin/pixel', 'sec.html')
    patch = None
    if month:
        hit = re.search(r'<td>(' + re.escape(month) + r'[^<]*)</td>', text('sec.html'))
        patch = hit.group(1) if hit else None
    if not patch:
        print('未能从公告页匹配补丁等级，按原脚本的兜底逻辑取当月 05')
        patch = (month + '-05') if month else build_no[:4] + '-05'
    print('安全补丁:', patch)

    prop = [
        'MANUFACTURER=Google',
        f'MODEL={models[a.device]}',
        f'FINGERPRINT=google/{a.device}_beta/{a.device}:CANARY/{build_no}/{build_id}:user/release-keys',
        f'PRODUCT={a.device}_beta',
        f'DEVICE={a.device}',
        f'SECURITY_PATCH={patch}',
        f'DEVICE_INITIAL_SDK_INT={FIRST_API.get(a.device, 34)}',
    ]
    open(a.out, 'w').write('\n'.join(prop) + '\n')
    print('已写入', a.out)
    mod = '/data/adb/modules/playintegrityfix'
    print('\n下一步（手机侧）:')
    for c in (
        f'adb push {a.out} /data/local/tmp/pif.prop',
        f"adb shell \"su -c 'cp /data/local/tmp/pif.prop {mod}/pif.prop'\"",
        f"adb shell \"su -c 'cd {mod} && sh ./migrate.sh -i -a pif.prop'\"",
        f"adb shell \"su -c 'sh {mod}/killpi.sh'\"",
    ):
        print('  ' + c)


if __name__ == '__main__':
    main()