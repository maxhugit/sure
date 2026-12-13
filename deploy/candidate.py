import json, subprocess as sp, sys
from pathlib import Path
base = Path('/mnt/pool/appdata/sure')
def inspect(name):
    return json.loads(sp.check_output(['docker','inspect',name]))[0]
def args(name, verify=False):
    old=inspect(name)
    cfg=old['Config']
    net=old['HostConfig']['NetworkMode']
    assert list(old['NetworkSettings']['Networks'])==[net]
    assert not old['HostConfig']['PortBindings']
    assert not old['NetworkSettings']['Networks'][net]['IPAMConfig']
    result=['--network',net,'--security-opt=no-new-privileges','--env-file',str(base/'sure.env')]
    keys={'SELF_HOSTED','DB_HOST','DB_PORT','POSTGRES_DB','POSTGRES_USER','TZ','REDIS_URL','HOST_OS','HOST_HOSTNAME','HOST_CONTAINERNAME'}
    for e in cfg['Env']:
        if e.split('=',1)[0] in keys:
            result.extend(['-e',e])
    for key,value in cfg['Labels'].items():
        if key.startswith('net.unraid.'):
            result.extend(['--label',key+'='+value])
    if not verify:
        for mount in old['Mounts']:
            if mount['Destination']!='/run/sure-paperless':
                assert mount['Type']=='bind'
                result.extend(['-v',mount['Source']+':'+mount['Destination']+(':rw' if mount['RW'] else ':ro')])
    if name=='Sure':
        result.extend(['-v',str(base/'paperless')+':/run/sure-paperless:ro'])
    return result
if __name__=='__main__':
    sp.run(['docker','run','--rm',*args('Sure',True),'-e','PGOPTIONS=-c default_transaction_read_only=on',
            '-v',str(Path(__file__).resolve().with_name('verify.rb'))+':/tmp/verify.rb:ro',
            sys.argv[1],'bin/rails','runner','/tmp/verify.rb'],check=True)
