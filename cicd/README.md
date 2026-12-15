# Deel 2 – CI/CD Pipelines & Unit Testing

| Map | Opdracht (presentatie *CI/CD Pipelines and Unit Testing*) |
|---|---|
| `sample_deployment/sample_deployment.sh` | Taak "Preparing Pipelines – Creating a bash script" (dia 20) |
| `unittest/calc.py`, `test_calc.py` | Unit tests calculator (dia 24–25) |
| `unittest/subnetting.py`, `test_subnetting.py` | Taak "Subnetting Script" + unit tests (dia 26–28) |
| `client_api/test_flask_app_login.py` | Taak "Practice Client API request": curl-script → Python `requests` |
| `jenkins/Jenkinsfile`, `Dockerfile.test` | Extra: pipeline voor deze repo (unit tests → build → deploy → test) |

## 1. Bashscript sample_deployment (in LABVM)
```bash
bash cicd/sample_deployment/sample_deployment.sh          # download, Dockerfile, build, run, test, log
cat ~/sample_deployment/sample_deploy_log                 # log met datum/tijd, image- en containerinfo
bash cicd/sample_deployment/sample_deployment.sh cleanup  # stoppen (--rm verwijdert de container) + image weg
```
Draait er al iets op poort 5050: `HOST_PORT=5051 bash cicd/sample_deployment/sample_deployment.sh`

## 2. Unit tests
```bash
cd cicd/unittest
python3 -m unittest -v test_calc test_subnetting   # punt per geslaagde test, F bij een fout
python3 subnetting.py 50                           # voorbeeld: 50 hosts -> /26
```

## 3. Client API in Python
```bash
pip3 install requests
python3 cicd/client_api/test_flask_app_login.py                              # lokaal (https://127.0.0.1:5555)
python3 cicd/client_api/test_flask_app_login.py https://10.10.20.123:55555   # via router in CML
```

## 4. Lab 6.3.6 – Build a CI/CD Pipeline Using Jenkins
**Tip:** zet de sandbox-VPN uit voor dit lab. Met de VPN aan werkt DNS niet in de VM en ook niet in Docker.

1. **GitHub-repo `sample-app`** aanmaken (zonder README). In de VM:
   ```bash
   cd ~/labs/devnet-src/jenkins/sample-app
   git config --global user.name "berkayyesilot"
   git config --global user.email "<jouw e-mail>"
   git init
   git remote add origin https://github.com/berkayyesilot/sample-app.git
   git add . && git commit -m "Committing sample-app files."
   git branch -M master && git push -u origin master
   ```
   Bij `git push` vraagt Git een gebruikersnaam en als wachtwoord een **Personal Access Token**
   (GitHub → Settings → Developer settings → Personal access tokens).
2. **Poort 8080 → 5050** in `sample_app.py` en drie keer in `sample-app.sh`. Test met
   `bash ./sample-app.sh` en `http://localhost:5050`, daarna commit + push.
3. **Jenkins starten:**
   ```bash
   docker pull jenkins/jenkins:lts
   docker run --rm -u root -p 8080:8080 -v jenkins-data:/var/jenkins_home \
     -v $(which docker):/usr/bin/docker -v /var/run/docker.sock:/var/run/docker.sock \
     -v "$HOME":/home --name jenkins_server jenkins/jenkins:lts
   ```
   Het admin-wachtwoord staat in de uitvoer (of: `docker exec -it jenkins_server cat /var/jenkins_home/secrets/initialAdminPassword`).
4. **Jenkins configureren:** `http://localhost:8080` → wachtwoord → *Install suggested plugins* →
   *Skip and continue as admin* → *Save and Finish* → *Start using Jenkins*.
5. **BuildAppJob** (Freestyle project): Git-URL `https://github.com/berkayyesilot/sample-app.git`
   (+ credentials als de repo privé is), branch `*/master`, Build step *Execute shell*: `bash ./sample-app.sh`.
   *Build Now* → `http://localhost:5050` werkt.
6. **TestAppJob** (Freestyle): eerst `docker stop samplerunning && docker rm samplerunning`.
   Build Trigger: *Build after other projects are built* → `BuildAppJob`. Execute shell:
   ```bash
   if curl http://172.17.0.1:5050/ | grep "You are calling me from 172.17.0.1"; then exit 0; else exit 1; fi
   ```
   BuildAppJob opnieuw bouwen → TestAppJob start automatisch en eindigt met SUCCESS.
7. **SamplePipeline** (Pipeline):
   ```groovy
   node {
       stage('Preparation') {
           catchError(buildResult: 'SUCCESS') {
               sh 'docker stop samplerunning'
               sh 'docker rm samplerunning'
           }
       }
       stage('Build') {
           build 'BuildAppJob'
       }
       stage('Results') {
           build 'TestAppJob'
       }
   }
   ```
   *Build Now* → de Stage View toont drie groene stages.

### Extra: pipeline voor flask-deployment
New Item → *Pipeline* → `FlaskDeployPipeline` → Definition *Pipeline script from SCM* → Git
`https://github.com/berkayyesilot/flask-deployment.git`, branch `*/main`, Script Path `cicd/jenkins/Jenkinsfile`.
De pipeline voert alle unit tests uit in een testimage, bouwt beide images, start ze op poort 15050/15555
en doet een smoke test. Faalt één unit test, dan stopt de pipeline vóór de build.

## Theorie in het kort
- **CI** (Continuous Integration): elke wijziging wordt automatisch gebouwd en getest.
- **CD** (Continuous Delivery/Deployment): een geslaagde build wordt automatisch klaargezet of uitgerold.
- **Unit test**: test één functie los van de rest (± 70% van alle tests, de basis van de testpiramide).
- **Bashscript vs. pipeline-tool**: een script is lineair; Jenkins geeft stages, triggers,
  logging per stap, geschiedenis en stopt de keten als een stap faalt.
- **FaaS**: kleine functies in de cloud die op een event draaien (AWS Lambda, Azure Functions),
  zonder servers te beheren; je betaalt alleen als de functie draait.
