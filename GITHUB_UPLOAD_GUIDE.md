# GitHub upload guide

1. Create a new private or public GitHub repository for the coursework.
2. Extract this project and open the root folder in VS Code.
3. Check `.gitignore` and confirm `.env` is not staged. Never upload AWS credentials or real guest data.
4. Run `git init` only if the extracted folder is not already a Git repository.
5. Run:

```powershell
git add .
git status
git commit -m "Prepare Aurelia hotel reservation DevOps project"
git branch -M main
git remote add origin https://github.com/YOUR-USERNAME/YOUR-REPOSITORY.git
git push -u origin main
```

If a Git remote already exists, do not add it again; check it with `git remote -v` and push to the correct repository.
