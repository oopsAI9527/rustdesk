# runs cmd/$VM/*.sh in order as they appear on the branch and publishes the text (pictures encrypted)
export W=$PWD; mkdir -p $W/out pub done; cd pub; git init -q; git config user.name e2e; git config user.email e2e@example.com; git remote add o https://x-access-token:$GH_TOKEN@github.com/$GITHUB_REPOSITORY; cd ..
publish() {
  sed -E "s/\b[0-9]{9,10}\b/<num>/g" $W/now.txt > pub/$1.txt
  if [ -n "$(ls out)" ]; then tar cz out | openssl smime -encrypt -aes256 -binary -outform DER -out pub/$1.tgz.p7 files/cert.pem; rm -rf out/*; fi
  ( cd pub; git add -A; git commit -q -m out; for i in 1 2 3; do git push -q -f o HEAD:refs/heads/e2e/cosmic-out-$VM && break; sleep 3; done )
}
idle=0
while [ $idle -lt 360 ]; do
  git fetch -q origin e2e/cosmic-loop && git archive FETCH_HEAD files | tar x
  f=$(git ls-tree --name-only FETCH_HEAD cmd/$VM/ | while read x; do [ -e done/$(basename $x) ] || { echo $x; break; }; done)
  if [ -z "$f" ]; then sleep 10; idle=$((idle+1)); continue; fi
  idle=0; b=$(basename $f .sh); git show FETCH_HEAD:$f > c.sh; touch done/$b.sh; echo "=== $b $(date -u +%T)"
  timeout 4200 bash -c ". files/lib.sh; . ./c.sh" 2>&1 | tee now.txt; echo "--- end $(date -u +%T)" >> now.txt; publish $b
  [ $b = 99-stop ] && break
done
