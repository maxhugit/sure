"""Run from the trusted local copy on Unraid, never from downloaded source."""
import base64, datetime, fcntl, json, os, re, subprocess as sp, sys
import tarfile, tempfile, time
from pathlib import Path
from candidate import args, base, inspect

os.umask(0o077)
root = base / 'release'
repo = 'maxhugit/sure'
api = 'https://api.github.com/repos/' + repo
stable = 'localhost/sure-paperless:validated'
previous = 'localhost/sure-paperless:previous'
names = ['Sure', 'Sure-Worker']
templates = Path('/boot/config/plugins/dockerMan/templates-user')
lock = (root / 'deployment.lock').open('w')
fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)

def run(*cmd):
    sp.run(cmd, check=True)

def get(url):
    return sp.check_output(['curl','-fsSL','--proto','=https','--max-time','90','--retry','2',url])

def github(path):
    return json.loads(get(api + path))

def healthy(name):
    c = inspect(name)
    if not c['State']['Running']:
        return False
    if name == 'Sure-Worker':
        return 'sidekiq' in sp.check_output(['docker','top',name,'-eo','pid,args'],text=True).lower()
    addr = c['NetworkSettings']['Networks'][c['HostConfig']['NetworkMode']]['IPAddress']
    return sp.run(['curl','--noproxy','*','--max-time','4','-sf','-o','/dev/null',
                   'http://' + addr + ':3000/up']).returncode == 0

def check():
    for _ in range(45):
        if all(healthy(n) for n in names):
            time.sleep(4)
            if all(healthy(n) for n in names):
                return
        time.sleep(2)
    raise RuntimeError('health checks failed')

def template(name):
    return templates / ('my-' + name + '.xml')

def write_atomic(path, data):
    tmp = path.with_suffix(path.suffix + '.new')
    tmp.write_bytes(data)
    tmp.replace(path)

def backup():
    # Keep one verified snapshot for the immediately preceding installation.
    path = root / 'sure-pre-update.dump'
    part = path.with_suffix('.partial')
    with part.open('wb') as out:
        sp.run(['docker','exec','PostgreSQL','sh','-ec',
                'pg_dump -Fc -U "$POSTGRES_USER" sure_production'],stdout=out,check=True)
    with part.open('rb') as src:
        sp.run(['docker','exec','-i','PostgreSQL','pg_restore','-l'],stdin=src,stdout=sp.DEVNULL,check=True)
    part.replace(path)

def deploy(image, release):
    old = {n: inspect(n) for n in names}
    assert old[names[0]]['Image'] == old[names[1]]['Image']
    config = {n: template(n).read_bytes() for n in names}
    updated = {}
    params = {}
    for name in names:
        data = config[name].decode()
        source = '<Repository>' + old[name]['Config']['Image'] + '</Repository>'
        assert data.count(source) == 1
        data = data.replace(source,'<Repository>'+stable+'</Repository>')
        if name == 'Sure' and '/run/sure-paperless' not in data:
            assert data.count('</ExtraParams>') == 1
            data = data.replace('</ExtraParams>', ' -v ' + str(base / 'paperless') + ':/run/sure-paperless:ro</ExtraParams>')
        updated[name] = data.encode()
        params[name] = args(name)
        write_atomic(root / (name+'.previous.xml'), config[name])
    check()
    run('docker','tag',old['Sure']['Image'],previous)
    moved, created = [], []
    try:
        for name in reversed(names):
            run('docker','stop','-t','60',name)
            run('docker','rename',name,name+'-pre-update')
            moved.append(name)
        backup()
        run('docker','tag',image,stable)
        for name in names:
            run('docker','create','--name',name,*params[name],stable,*old[name]['Config']['Cmd'])
            created.append(name)
            # Refuse changes to application settings inherited from Unraid.
            env = lambda c: dict(e.split('=',1) for e in c['Config']['Env'])
            oldenv, newenv = env(old[name]), env(inspect(name))
            for k in oldenv.keys() - env(inspect(old[name]['Image'])).keys():
                if newenv.get(k) != oldenv[k]:
                    raise RuntimeError('Environment differs: '+k)
        run('docker','start','Sure')
        for _ in range(90):
            if healthy('Sure'):
                break
            time.sleep(2)
        else:
            raise RuntimeError('Web startup failed')
        run('docker','start','Sure-Worker')
        check()
        with (root/'verify.rb').open('rb') as src:
            sp.run(['docker','exec','-i','-e','PGOPTIONS=-c default_transaction_read_only=on','Sure','bin/rails','runner','-'],stdin=src,check=True)
        for n in names:
            if updated[n]!=config[n]:
                write_atomic(template(n),updated[n])
        write_atomic(root/'installed.json',json.dumps(release).encode())
    except BaseException:
        for n in reversed(created):
            sp.run(['docker','rm','-f',n])
        run('docker','tag',previous,stable)
        for n in reversed(moved):
            run('docker','rename',n+'-pre-update',n)
        for n in names:
            if template(n).read_bytes()!=config[n]:
                write_atomic(template(n),config[n])
            run('docker','start',n)
        check()
        raise
    for n in moved:
        run('docker','rm',n+'-pre-update')

def main():
    release = json.loads(base64.b64decode(github('/contents/release.json?ref=main')['content']))
    code, version, image = (release[k] for k in ['code','version','base'])
    assert re.fullmatch('[a-f0-9]{40}',code) and re.fullmatch(r'\d+\.\d+\.\d+',version)
    assert re.fullmatch(r'ghcr.io/we-promise/sure@sha256:[0-9a-f]{64}',image)
    state = root/'installed.json'
    if state.exists() and json.loads(state.read_text()) == release:
        print('Already installed',version)
        return
    versions = lambda s: tuple(map(int,s.split('.')))
    current = sp.check_output(['docker','exec','Sure','cat','/rails/.sure-version'],text=True).strip()
    if versions(version)<versions(current):
        raise RuntimeError('Downgrade refused')
    runs = github('/actions/workflows/release.yml/runs?head_sha='+code+'&status=success')['workflow_runs']
    if not any(r['head_branch']=='main' and r['event'] in ['push','schedule','workflow_dispatch'] and r['head_sha']==code for r in runs):
        raise RuntimeError('No successful release job')
    with tempfile.TemporaryDirectory(dir=root) as tmp:
        archive=Path(tmp)/'source.tar.gz'
        archive.write_bytes(get('https://codeload.github.com/'+repo+'/tar.gz/'+code))
        with tarfile.open(archive) as tar:
            for obj in tar:
                rel=obj.name.partition('/')[2]
                if obj.isfile() and re.fullmatch(r'Dockerfile|\.dockerignore|extension/[a-z_]+(?:\.[a-z]+)+',rel):
                    path=Path(tmp)/rel
                    path.parent.mkdir(exist_ok=True)
                    path.write_bytes(tar.extractfile(obj).read())
        candidate='localhost/sure-paperless:candidate'
        run('docker','build','--network=none','--no-cache','--build-arg','BASE='+image,'-t',candidate,tmp)
        assert inspect(candidate)['Config']['Labels']['org.opencontainers.image.revision']==release['upstream']
        from quarterly.build import build
        build(candidate, 'localhost/sure-paperless:quarterly')
        candidate='localhost/sure-paperless:quarterly'
        from flows.build import build as build_flows
        build_flows(candidate, 'localhost/sure-paperless:flows')
        candidate='localhost/sure-paperless:flows'
        from finance.build import build as build_finance
        build_finance(candidate, 'localhost/sure-paperless:finance')
        candidate='localhost/sure-paperless:finance'
        from peaks.build import build as build_peaks
        build_peaks(candidate, 'localhost/sure-paperless:peaks')
        candidate='localhost/sure-paperless:peaks'
        run('python3',str(root/'candidate.py'),candidate)
        if '--check' not in sys.argv:
            deploy(candidate,release)
    print(datetime.datetime.now().isoformat(),version,code,'OK')

if __name__=='__main__':
    main()
