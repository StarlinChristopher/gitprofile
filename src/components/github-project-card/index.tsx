import { Fragment, useMemo, useState } from 'react';
import { AiOutlineFork, AiOutlineStar, AiOutlineGithub } from 'react-icons/ai';
import { MdInsertLink } from 'react-icons/md';
import { ga, getLanguageColor, skeleton } from '../../utils';
import { GithubProject } from '../../interfaces/github-project';

const GithubProjectCard = ({
  header,
  githubProjects,
  loading,
  limit,
  googleAnalyticsId,
}: {
  header: string;
  githubProjects: GithubProject[];
  loading: boolean;
  limit: number;
  googleAnalyticsId?: string;
}) => {
  const [selectedLanguage, setSelectedLanguage] = useState('All');
  const [search, setSearch] = useState('');
  const languages = useMemo(
    () =>
      [
        ...new Set(
          githubProjects.map((project) => project.language).filter(Boolean),
        ),
      ].sort(),
    [githubProjects],
  );
  const filteredProjects = useMemo(() => {
    const normalizedSearch = search.trim().toLowerCase();
    return githubProjects.filter((project) => {
      const matchesLanguage =
        selectedLanguage === 'All' || project.language === selectedLanguage;
      const matchesSearch =
        !normalizedSearch ||
        `${project.name} ${project.description}`
          .toLowerCase()
          .includes(normalizedSearch);
      return matchesLanguage && matchesSearch;
    });
  }, [githubProjects, search, selectedLanguage]);

  if (!loading && githubProjects.length === 0) {
    return;
  }

  const renderSkeleton = () => {
    const array = [];
    for (let index = 0; index < limit; index++) {
      array.push(
        <div className="card shadow-md card-sm bg-base-100" key={index}>
          <div className="flex justify-between flex-col p-8 h-full w-full">
            <div>
              <div className="flex items-center">
                <span>
                  <h5 className="card-title text-lg">
                    {skeleton({
                      widthCls: 'w-32',
                      heightCls: 'h-8',
                      className: 'mb-1',
                    })}
                  </h5>
                </span>
              </div>
              <div className="mb-5 mt-1">
                {skeleton({
                  widthCls: 'w-full',
                  heightCls: 'h-4',
                  className: 'mb-2',
                })}
                {skeleton({ widthCls: 'w-full', heightCls: 'h-4' })}
              </div>
            </div>
            <div className="flex justify-between">
              <div className="flex grow">
                <span className="mr-3 flex items-center">
                  {skeleton({ widthCls: 'w-12', heightCls: 'h-4' })}
                </span>
                <span className="flex items-center">
                  {skeleton({ widthCls: 'w-12', heightCls: 'h-4' })}
                </span>
              </div>
              <div>
                <span className="flex items-center">
                  {skeleton({ widthCls: 'w-12', heightCls: 'h-4' })}
                </span>
              </div>
            </div>
          </div>
        </div>,
      );
    }

    return array;
  };

  const renderProjects = () => {
    return filteredProjects.map((item, index) => (
      <a
        className="card shadow-md card-sm bg-base-100 cursor-pointer project-card-motion"
        style={{ animationDelay: `${Math.min(index, 8) * 55}ms` }}
        href={item.html_url}
        key={index}
        onClick={(e) => {
          e.preventDefault();

          try {
            if (googleAnalyticsId) {
              ga.event('Click project', { project: item.name });
            }
          } catch (error) {
            console.error(error);
          }

          window?.open(item.html_url, '_blank');
        }}
      >
        <div className="flex justify-between flex-col p-8 h-full w-full">
          <div>
            <div className="flex items-center truncate">
              <div className="card-title text-lg tracking-wide flex text-base-content opacity-60">
                <MdInsertLink className="my-auto" />
                <span>{item.name}</span>
              </div>
            </div>
            <p className="mb-5 mt-1 text-base-content text-sm">
              {item.description}
            </p>
          </div>
          <div className="flex justify-between text-sm text-base-content truncate">
            <div className="flex grow opacity-60">
              <span className="mr-3 flex items-center">
                <AiOutlineStar className="mr-0.5" />
                <span>{item.stargazers_count}</span>
              </span>
              <span className="flex items-center">
                <AiOutlineFork className="mr-0.5" />
                <span>{item.forks_count}</span>
              </span>
            </div>
            <div>
              <span className="flex items-center">
                <div
                  className="w-3 h-3 rounded-full mr-1 opacity-60"
                  style={{ backgroundColor: getLanguageColor(item.language) }}
                />
                <span>{item.language}</span>
              </span>
            </div>
          </div>
        </div>
      </a>
    ));
  };

  return (
    <Fragment>
      <div className="col-span-1 lg:col-span-2">
        <div className="card bg-base-200 shadow-xl border border-base-300">
          <div className="card-body p-8">
            {/* Enhanced Header Section */}
            <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4 mb-8">
              <div className="flex items-center space-x-3">
                {loading ? (
                  skeleton({
                    widthCls: 'w-12',
                    heightCls: 'h-12',
                    className: 'rounded-xl',
                  })
                ) : (
                  <div className="flex items-center justify-center w-12 h-12 bg-primary/10 rounded-xl">
                    <AiOutlineGithub className="text-2xl" />
                  </div>
                )}
                <div className="min-w-0 flex-1">
                  <h3 className="text-base sm:text-lg font-bold text-base-content truncate">
                    {loading
                      ? skeleton({ widthCls: 'w-48', heightCls: 'h-8' })
                      : header}
                  </h3>
                  <div className="text-base-content/60 text-xs sm:text-sm mt-1 truncate">
                    {loading
                      ? skeleton({ widthCls: 'w-32', heightCls: 'h-4' })
                      : `Showing ${filteredProjects.length} of ${githubProjects.length} repositories`}
                  </div>
                </div>
              </div>
            </div>

            {!loading && githubProjects.length > 0 && (
              <div className="mb-6 flex flex-col sm:flex-row gap-3 sm:items-center">
                <span
                  className="text-sm text-base-content/60"
                  aria-live="polite"
                >
                  {filteredProjects.length} shown
                </span>
                <input
                  aria-label="Search repositories"
                  className="input input-bordered input-sm"
                  placeholder="Search projects"
                  type="search"
                  value={search}
                  onChange={(event) => setSearch(event.target.value)}
                />
                <label className="sr-only" htmlFor="project-language-filter">
                  Filter by language
                </label>
                <select
                  id="project-language-filter"
                  className="select select-bordered select-sm"
                  value={selectedLanguage}
                  onChange={(event) => setSelectedLanguage(event.target.value)}
                >
                  <option value="All">All languages</option>
                  {languages.map((language) => (
                    <option key={language} value={language}>
                      {language}
                    </option>
                  ))}
                </select>
                {(search || selectedLanguage !== 'All') && (
                  <button
                    className="btn btn-ghost btn-sm"
                    type="button"
                    onClick={() => {
                      setSearch('');
                      setSelectedLanguage('All');
                    }}
                  >
                    Clear filters
                  </button>
                )}
              </div>
            )}

            {/* Projects Grid */}
            <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
              {loading ? renderSkeleton() : renderProjects()}
              {!loading && filteredProjects.length === 0 && (
                <p className="col-span-full py-8 text-center text-base-content/60">
                  No projects match those filters.
                </p>
              )}
            </div>
          </div>
        </div>
      </div>
    </Fragment>
  );
};

export default GithubProjectCard;
