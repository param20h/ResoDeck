const [owner, repository] = (process.env.GITHUB_REPOSITORY ?? "").split("/");
const isGitHubPages = process.env.GITHUB_ACTIONS === "true";
const isUserOrOrganizationSite = repository === `${owner}.github.io`;
const basePath = isGitHubPages && repository && !isUserOrOrganizationSite
  ? `/${repository}`
  : "";

/** @type {import("next").NextConfig} */
const nextConfig = {
  output: "export",
  trailingSlash: true,
  basePath,
  env: {
    NEXT_PUBLIC_BASE_PATH: basePath,
  },
};

module.exports = nextConfig;
