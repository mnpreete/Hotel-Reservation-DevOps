#!/usr/bin/env python3
"""Measure actual HTTP responses during a planned staging release."""
import argparse,csv,time,urllib.request,urllib.error
from datetime import datetime,timezone
p=argparse.ArgumentParser();p.add_argument('url');p.add_argument('--seconds',type=int,default=300);p.add_argument('--output',default='availability.csv');a=p.parse_args()
if a.seconds<1: p.error('--seconds must be positive')
start=time.monotonic(); total=fail=0; streak=longest=0
with open(a.output,'w',newline='') as f:
 w=csv.writer(f);w.writerow(['utc_timestamp','http_status','elapsed_ms','ok'])
 while time.monotonic()-start<a.seconds:
  t=time.monotonic(); stamp=datetime.now(timezone.utc).isoformat();status=0
  try:
   with urllib.request.urlopen(a.url,timeout=3) as r:status=r.status
  except urllib.error.HTTPError as e:status=e.code
  except Exception:pass
  ok=200<=status<300;total+=1;fail+=not ok;streak=0 if ok else streak+1;longest=max(longest,streak)
  w.writerow([stamp,status,round((time.monotonic()-t)*1000,1),int(ok)]);f.flush();time.sleep(max(0,1-(time.monotonic()-t)))
print(f'Requests={total}; failed={fail}; failure rate={fail/total:.2%}; longest consecutive failed samples={longest}. Sample count is not exact outage duration; inspect timestamp intervals.')
