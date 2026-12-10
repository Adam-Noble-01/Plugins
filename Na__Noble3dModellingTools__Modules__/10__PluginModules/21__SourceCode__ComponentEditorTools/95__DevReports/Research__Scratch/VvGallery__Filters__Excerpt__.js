
/* ===== Na__Feature__ProjectGallery__FilterPanel.jsx lines 33,107 ===== */
// -----------------------------------------------------------------------------
// REGION | FilterPanel Component
// -----------------------------------------------------------------------------

    // MODULE CONSTANTS | Asset Paths
    // ------------------------------------------------------------
    const ValeVisionGallery__FilterPanel__FUNNEL_ICON_SRC = '04__Assets__AppGraphics/Na__Icon__FilterFunnel__.svg'; // <-- Funnel SVG asset path
    // ---------------------------------------------------------------


    // COMPONENT | Collapsible Filter Panel with Animated Drawer
    // ------------------------------------------------------------
    function FilterPanel({ filterArtist, filterDesigner, artistOptions, designerOptions, onArtistChange, onDesignerChange, sortBy, onSortChange }) {

        // MODULE VARIABLES | Open/Closed Toggle State
        // ---------------------------------------------------------------
        const [isOpen, setIsOpen] = React.useState(false);                   // <-- Tracks drawer visibility
        // ---------------------------------------------------------------


        // SUB FUNCTION | Toggle Drawer Open or Closed
        // ---------------------------------------------------------------
        const handleToggle = () => {
            setIsOpen(prev => !prev);                                         // <-- Flip open state on each click
        };
        // ---------------------------------------------------------------


        return (
            <div className="filter-panel">

                <button
                    className={`filter-panel__toggle${isOpen ? ' filter-panel__toggle--open' : ''}`}
                    onClick={handleToggle}
                    aria-expanded={isOpen}
                    aria-label={isOpen ? 'Close project filters' : 'Open project filters'}
                    type="button"
                >
                    <img
                        src={ValeVisionGallery__FilterPanel__FUNNEL_ICON_SRC}
                        alt=""
                        className="filter-panel__toggle-icon"
                        aria-hidden="true"
                        width="14"
                        height="14"
                    />
                    <span className={`filter-panel__toggle-text${isOpen ? ' filter-panel__toggle-text--hidden' : ''}`}>
                        Project Filters
                    </span>
                </button>

                <div
                    className={`filter-panel__drawer${isOpen ? ' filter-panel__drawer--open' : ''}`}
                    aria-hidden={!isOpen}
                >
                    <FilterControls
                        filterArtist={filterArtist}
                        filterDesigner={filterDesigner}
                        artistOptions={artistOptions}
                        designerOptions={designerOptions}
                        onArtistChange={onArtistChange}
                        onDesignerChange={onDesignerChange}
                    />
                    <SortControls
                        sortBy={sortBy}
                        onSortChange={onSortChange}
                    />
                </div>

            </div>
        );
    }
    // ---------------------------------------------------------------

// endregion -------------------------------------------------------------------

/* ===== Na__Feature__ProjectGallery__FilterControls.jsx lines 32,98 ===== */
    // COMPONENT | Artist and Designer Filter Dropdown Controls
    // ------------------------------------------------------------
    function FilterControls({ filterArtist, filterDesigner, artistOptions, designerOptions, onArtistChange, onDesignerChange }) {

        // SUB FUNCTION | Handle Artist Filter Change
        // ---------------------------------------------------------------
        const handleArtistChange = (event) => {
            onArtistChange(event.target.value);                              // <-- Pass artist filter value to parent
        };
        // ---------------------------------------------------------------


        // SUB FUNCTION | Handle Designer Filter Change
        // ---------------------------------------------------------------
        const handleDesignerChange = (event) => {
            onDesignerChange(event.target.value);                            // <-- Pass designer filter value to parent
        };
        // ---------------------------------------------------------------


        return (
            <>
                <div className="project-gallery__sort-control">
                    <label
                        htmlFor="filter-artist-select"
                        className="project-gallery__sort-label"
                    >
                        Artist:
                    </label>
                    <select
                        id="filter-artist-select"
                        className="project-gallery__sort-select"
                        value={filterArtist}
                        onChange={handleArtistChange}
                        aria-label="Filter projects by concept artist"
                    >
                        <option value="all">All Artists</option>
                        {artistOptions.map(artist => (
                            <option key={artist} value={artist}>{artist}</option>
                        ))}
                    </select>
                </div>

                <div className="project-gallery__sort-control">
                    <label
                        htmlFor="filter-designer-select"
                        className="project-gallery__sort-label"
                    >
                        Designer:
                    </label>
                    <select
                        id="filter-designer-select"
                        className="project-gallery__sort-select"
                        value={filterDesigner}
                        onChange={handleDesignerChange}
                        aria-label="Filter projects by designer"
                    >
                        <option value="all">All Designers</option>
                        {designerOptions.map(designer => (
                            <option key={designer} value={designer}>{designer}</option>
                        ))}
                    </select>
                </div>
            </>
        );
    }
    // ---------------------------------------------------------------

/* ===== Na__Feature__ProjectGallery__SortControls.jsx lines 24,61 ===== */
    // COMPONENT | Sort Dropdown Control
    // ------------------------------------------------------------
    function SortControls({ sortBy, onSortChange }) {
        
        // SUB FUNCTION | Handle Sort Option Change
        // ---------------------------------------------------------------
        const handleSortChange = (event) => {
            onSortChange(event.target.value);                                // <-- Pass sort option to parent
        };
        // ---------------------------------------------------------------
        
        
        return (
            <div className="project-gallery__sort-control">
                <label 
                    htmlFor="sort-select" 
                    className="project-gallery__sort-label"
                >
                    Sort by:
                </label>
                <select 
                    id="sort-select"
                    className="project-gallery__sort-select"
                    value={sortBy}
                    onChange={handleSortChange}
                    aria-label="Sort projects by"
                >
                    <option value="date-newest">Date - Newest First</option>
                    <option value="date-oldest">Date - Oldest First</option>
                    <option value="name-asc">Name - A to Z</option>
                    <option value="name-desc">Name - Z to A</option>
                    <option value="code-asc">Project Code - A to Z</option>
                    <option value="code-desc">Project Code - Z to A</option>
                </select>
            </div>
        );
    }
    // ---------------------------------------------------------------

/* ===== Na__Feature__ProjectGallery__SearchBox.jsx lines 25,68 ===== */
    // COMPONENT | Search Box with Clear Button
    // ------------------------------------------------------------
    function SearchBox({ searchTerm, onSearchChange }) {
        
        // SUB FUNCTION | Handle Search Input Change
        // ---------------------------------------------------------------
        const handleInputChange = (event) => {
            onSearchChange(event.target.value);                              // <-- Pass search term to parent
        };
        // ---------------------------------------------------------------
        
        
        // SUB FUNCTION | Clear Search Input
        // ---------------------------------------------------------------
        const handleClear = () => {
            onSearchChange('');                                              // <-- Clear search term in parent
        };
        // ---------------------------------------------------------------
        
        
        return (
            <div className="project-gallery__search-box">
                <input
                    type="text"
                    className="project-gallery__search-input"
                    placeholder="Search projects..."
                    value={searchTerm}
                    onChange={handleInputChange}
                    aria-label="Search projects by name or code"
                />
                {searchTerm && (
                    <button
                        className="project-gallery__search-clear"
                        onClick={handleClear}
                        aria-label="Clear search"
                        type="button"
                    >
                        ×
                    </button>
                )}
            </div>
        );
    }
    // ---------------------------------------------------------------

/* ===== Na__Feature__ProjectGallery__Main.jsx lines 52,67 ===== */
    // HELPER FUNCTION | Filter Projects by Concept Artist
    // ------------------------------------------------------------
    function filterByArtist(projects, filterArtist) {
        if (filterArtist === 'all') return projects;                          // <-- Skip filter when set to all
        return projects.filter(p => p.productionData?.conceptArtist === filterArtist);  // <-- Match artist name
    }
    // ---------------------------------------------------------------


    // HELPER FUNCTION | Filter Projects by Designer
    // ------------------------------------------------------------
    function filterByDesigner(projects, filterDesigner) {
        if (filterDesigner === 'all') return projects;                        // <-- Skip filter when set to all
        return projects.filter(p => p.productionData?.designer === filterDesigner);     // <-- Match designer name
    }
    // ---------------------------------------------------------------

/* ===== Na__Feature__ProjectGallery__Main.jsx lines 76,82 ===== */
        const [sortBy, setSortBy] = React.useState('date-newest');       // <-- Sort option state
        const [searchTerm, setSearchTerm] = React.useState('');          // <-- Search term state
        const [galleryMode, setGalleryMode] = React.useState('whitecard');  // <-- Gallery mode state (whitecard, maxmodel or blockout)
        const [filterArtist, setFilterArtist] = React.useState('all');   // <-- Active concept artist filter ('all' = unfiltered)
        const [filterDesigner, setFilterDesigner] = React.useState('all');  // <-- Active designer filter ('all' = unfiltered)
        const [artistOptions, setArtistOptions] = React.useState([]);    // <-- Artist names from master config
        const [designerOptions, setDesignerOptions] = React.useState([]); // <-- Designer names from master config

/* ===== Na__Feature__ProjectGallery__Main.jsx lines 147,171 ===== */
        // SUB FUNCTION | Handle Concept Artist Filter Change
        // ---------------------------------------------------------------
        const handleArtistChange = (newArtist) => {
            setFilterArtist(newArtist);                                  // <-- Update artist filter state
        };
        // ---------------------------------------------------------------


        // SUB FUNCTION | Handle Designer Filter Change
        // ---------------------------------------------------------------
        const handleDesignerChange = (newDesigner) => {
            setFilterDesigner(newDesigner);                              // <-- Update designer filter state
        };
        // ---------------------------------------------------------------


        // SUB FUNCTION | Handle Gallery Mode Change
        // ---------------------------------------------------------------
        const handleModeChange = (newMode) => {
            setGalleryMode(newMode);                                     // <-- Update gallery mode state
            window.ValeActivity && window.ValeActivity.Log('view.mode', { project: '', target: newMode + ' gallery' });   // <-- Activity ledger
            setSearchTerm('');                                           // <-- Clear search when switching modes
            setFilterArtist('all');                                      // <-- Reset artist filter when switching modes
            setFilterDesigner('all');                                    // <-- Reset designer filter when switching modes
        };

/* ===== Na__Feature__ProjectGallery__Main.jsx lines 208,213 ===== */
        const modeFilteredProjects     = filterProjectsByGalleryMode(projects, galleryMode);          // <-- Filter by gallery mode
        const scopeFilteredProjects    = filterProjectsByScope(modeFilteredProjects, myProjectsViewer, projectScope);   // <-- My Projects (Designers and Concept Artists)
        const artistFilteredProjects   = filterByArtist(scopeFilteredProjects, filterArtist);         // <-- Filter by concept artist
        const designerFilteredProjects = filterByDesigner(artistFilteredProjects, filterDesigner);    // <-- Filter by designer
        const sortedProjects           = sortProjects(designerFilteredProjects, sortBy);              // <-- Apply sorting
        const filteredProjects         = filterProjects(sortedProjects, searchTerm);                  // <-- Apply search filtering

/* ===== Na__Feature__ProjectGallery__Main.jsx lines 224,257 ===== */
                    <div className="project-gallery__controls">
                        <div className="project-gallery__controls-left">
                            <HamburgerMenu
                                onProjectEditorClick={onOpenProjectEditor}
                                onTimeAnalysisClick={onOpenTimeAnalysis}
                                onPurgeCacheClick={onPurgeCacheClick}
                                isBlockoutMode={galleryMode === 'blockout'}
                                onBlockoutModelsClick={handleBlockoutModelsClick}
                            />
                            <GalleryModeToggle
                                galleryMode={galleryMode}
                                onModeChange={handleModeChange}
                            />
                            <SearchBox
                                searchTerm={searchTerm}
                                onSearchChange={handleSearchChange}
                            />
                            <MyProjectsToggle
                                viewer={myProjectsViewer}
                                projectScope={projectScope}
                                onScopeChange={handleScopeChange}
                            />
                            <FilterPanel
                                filterArtist={filterArtist}
                                filterDesigner={filterDesigner}
                                artistOptions={artistOptions}
                                designerOptions={designerOptions}
                                onArtistChange={handleArtistChange}
                                onDesignerChange={handleDesignerChange}
                                sortBy={sortBy}
                                onSortChange={handleSortChange}
                            />
                        </div>
                    </div>

/* ===== Na__Feature__ProjectGallery__HamburgerMenu.jsx lines 75,91 ===== */
        // EFFECT | Close Menu When Clicking Outside
        // ---------------------------------------------------------------
        React.useEffect(() => {
            const handleClickOutside = (event) => {
                if (menuRef.current && !menuRef.current.contains(event.target)) {
                    setIsOpen(false);                                        // <-- Close menu
                }
            };
            
            if (isOpen) {
                document.addEventListener('mousedown', handleClickOutside);  // <-- Add event listener
            }
            
            return () => {
                document.removeEventListener('mousedown', handleClickOutside);  // <-- Cleanup listener
            };
        }, [isOpen]);
