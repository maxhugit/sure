from pathlib import Path
import tempfile, subprocess as sp
def build(source, target):
 root=Path(__file__).resolve().parent
 patch=(root/'finance.patch').read_text()
 files=[line[6:] for line in patch.splitlines() if line.startswith('+++ b/')]
 with tempfile.TemporaryDirectory() as work:
  out=Path(work)/'src'
  out.mkdir()
  cid=sp.check_output(['docker','create',source],text=True).strip()
  try:
   for file in files:
    assert file.startswith(('app/','config/locales/')) and '..' not in file
    (out/file).parent.mkdir(parents=True,exist_ok=True)
    sp.run(['docker','cp',cid+':/rails/'+file,str(out/file)],check=True)
  finally:
   sp.run(['docker','rm','-v',cid],check=True)
  sp.run(['git','apply','--check',str(root/'finance.patch')],cwd=out,check=True)
  sp.run(['git','apply',str(root/'finance.patch')],cwd=out,check=True)
  for addon in [*root.glob('[0-9]*.rb'), *root.glob('reporting_policy.yml')]:
   dest=out/('db/migrate' if addon.suffix=='.rb' else 'config/locales')/addon.name
   dest.parent.mkdir(parents=True,exist_ok=True)
   dest.write_bytes(addon.read_bytes())
  (out.parent/'Dockerfile').write_text('FROM '+source+'\nCOPY --chown=1000:1000 src/ /rails/\n')
  sp.run(['docker','build','--network=none','-t',target,work],check=True)
if __name__=='__main__':
 build('localhost/sure-paperless:validated','localhost/sure-paperless:finance')
