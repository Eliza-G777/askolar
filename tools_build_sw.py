# Kept for old instructions: the build now lives in tools/build.py (simulation list + offline file list).
import runpy, pathlib
runpy.run_path(str(pathlib.Path(__file__).parent / 'tools' / 'build.py'), run_name='__main__')
