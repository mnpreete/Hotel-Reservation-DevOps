"""Build an isolated, digest-pinned Fargate task; no JWT secret in its definition."""
import csv, json, re, sys
from pathlib import Path

registry = "250010902793.dkr.ecr.us-east-1.amazonaws.com/hotel-reservation-devops"
images = {}
with open("release-evidence/ecr-publish.tsv") as f:
    for r in csv.DictReader(f, delimiter="\t"):
        assert re.fullmatch(r"sha256:[0-9a-f]{64}", r["image_digest"])
        images[r["service"]] = registry + "@" + r["image_digest"]
assert set(images) == {"frontend-service", "user-service", "hotel-service", "booking-service"}

def container(name, image, group, essential=True, **kwargs):
    return dict(name=name, image=images[image], essential=essential,
        logConfiguration=dict(logDriver="awslogs", options={
            "awslogs-group": "/ecs/" + group, "awslogs-region": "us-east-1",
            "awslogs-stream-prefix": "aurelia-staging"}),
        **kwargs)

def env(**kwargs):
    return [dict(name=k, value=v) for k,v in kwargs.items()]

def mount(volume, path, ro=False):
    return dict(sourceVolume=volume, containerPath=path, readOnly=ro)

def dep(name, condition):
    return dict(containerName=name, condition=condition)

def health(command):
    return dict(command=command, interval=10, timeout=5, retries=3, startPeriod=90)

def backend(name, port, **extra):
    return container(name, name, name, environment=env(PORT=str(port),NODE_ENV="production",**extra),
        healthCheck=health(["CMD-SHELL", "node -e \"fetch('http://127.0.0.1:%d/health').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))\"" % port]))

init=container("secret-init","booking-service","booking-service",False,
    mountPoints=[mount("jwt","/run/staging-secret")],
    command=["node","-e","require('fs').writeFileSync('/run/staging-secret/jwt',require('crypto').randomBytes(32).toString('hex'),{mode:0o600})"])
user=backend("user-service",3000,DATA_FILE="/data/users.json")
booking=backend("booking-service",5000,DATA_FILE="/data/bookings.json")
for c,vol in [(user,"user-data"),(booking,"booking-data")]:
    c.update(dependsOn=[dep("secret-init","SUCCESS")],
        mountPoints=[mount("jwt","/run/staging-secret",True),mount(vol,"/data")],
        command=["sh","-ec",'export JWT_SECRET="$(cat /run/staging-secret/jwt)"; exec node services/'+c["name"]+'/server.js'])
hotel=backend("hotel-service",4000,BOOKING_SERVICE_URL="http://127.0.0.1:5000")
front=container("frontend-service","frontend-service","frontend-service",
    environment=env(USER_UPSTREAM="127.0.0.1:3000",HOTEL_UPSTREAM="127.0.0.1:4000",BOOKING_UPSTREAM="127.0.0.1:5000"),
    mountPoints=[mount("smoke","/run/staging-smoke",True)],
    portMappings=[dict(containerPort=80,protocol="tcp")],
    healthCheck=health(["CMD-SHELL","test -f /run/staging-smoke/passed && wget -qO- http://127.0.0.1/healthz >/dev/null"]))
# The smoke runner starts after the backends are healthy, but only requires frontend START.
# Frontend health is gated on the smoke marker, so failed CRUD prevents a healthy deployment.
prelude="""for (let i=0;i<30;i++) {
  try { if ((await fetch('http://127.0.0.1/healthz',{signal:AbortSignal.timeout(2000)})).ok) break; } catch {}
  if(i===29) throw Error('Gateway startup timeout');
  await new Promise(r=>setTimeout(r,1000));
}
"""
smoke=container("api-smoke","booking-service","booking-service",False,
    dependsOn=[dep("frontend-service","START")]+[dep(x,"HEALTHY") for x in ["user-service","hotel-service","booking-service"]],
    environment=env(SMOKE_BASE_URL="http://127.0.0.1:80",SMOKE_TEST_ALLOW_WRITE="1"),
    mountPoints=[mount("smoke","/run/staging-smoke")],
    command=["node","--input-type=module","-e",prelude+Path("ci/smoke-api.mjs").read_text()+"\n(await import('node:fs')).writeFileSync('/run/staging-smoke/passed','ok');\n"])
task=dict(family="aurelia-staging",networkMode="awsvpc",requiresCompatibilities=["FARGATE"],
    cpu="1024",memory="2048",runtimePlatform=dict(cpuArchitecture="X86_64",operatingSystemFamily="LINUX"),
    executionRoleArn="arn:aws:iam::250010902793:role/LabRole",
    volumes=[dict(name=n) for n in ["jwt","user-data","booking-data","smoke"]],
    containerDefinitions=[init,user,hotel,booking,front,smoke])
print(json.dumps(task,indent=2))
