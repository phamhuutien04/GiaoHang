/**
 * ShipMatch AI - Main Application Module
 * Handles UI interactions, navigation, and page routing
 */

const APP = (() => {
    // ==================== Initialization ====================

    function init() {
        setupNavigation();
        setupSmoothScroll();
        setupMobileMenu();
        setupAccessibility();
        trackPageView();
    }

    // ==================== Navigation ====================

    function setupNavigation() {
        const navbar = document.querySelector('.navbar');
        let lastScrollTop = 0;

        window.addEventListener('scroll', () => {
            const scrollTop = window.pageYOffset || document.documentElement.scrollTop;

            // Hide navbar on scroll down, show on scroll up
            if (scrollTop > lastScrollTop && scrollTop > 100) {
                navbar.style.boxShadow = 'var(--shadow-lg)';
            } else {
                navbar.style.boxShadow = 'var(--shadow-sm)';
            }

            lastScrollTop = scrollTop <= 0 ? 0 : scrollTop;
        });

        // Active link highlighting
        highlightActiveNavLink();
        window.addEventListener('scroll', highlightActiveNavLink);
    }

    function highlightActiveNavLink() {
        const sections = document.querySelectorAll('section[id]');
        const navLinks = document.querySelectorAll('.nav-link');

        let current = '';
        sections.forEach((section) => {
            const sectionTop = section.offsetTop;
            if (pageYOffset >= sectionTop - 200) {
                current = section.getAttribute('id');
            }
        });

        navLinks.forEach((link) => {
            link.classList.remove('active');
            if (link.getAttribute('href') === `#${current}`) {
                link.classList.add('active');
            }
        });
    }

    // ==================== Smooth Scrolling ====================

    function setupSmoothScroll() {
        document.querySelectorAll('a[href^="#"]').forEach((anchor) => {
            anchor.addEventListener('click', function (e) {
                e.preventDefault();

                const target = document.querySelector(this.getAttribute('href'));
                if (!target) return;

                const headerOffset = 80;
                const elementPosition = target.getBoundingClientRect().top;
                const offsetPosition = elementPosition + window.pageYOffset - headerOffset;

                window.scrollTo({
                    top: offsetPosition,
                    behavior: 'smooth',
                });
            });
        });
    }

    // ==================== Mobile Menu ====================

    function setupMobileMenu() {
        const navbarToggle = document.querySelector('.navbar-toggle');
        const navbarMenu = document.querySelector('.navbar-menu');

        if (!navbarToggle || !navbarMenu) return;

        navbarToggle.addEventListener('click', () => {
            navbarMenu.classList.toggle('active');
            updateToggleIcon();
        });

        // Close menu when link is clicked
        navbarMenu.querySelectorAll('a').forEach((link) => {
            link.addEventListener('click', () => {
                navbarMenu.classList.remove('active');
                updateToggleIcon();
            });
        });

        // Close menu when clicking outside
        document.addEventListener('click', (e) => {
            if (!navbarToggle.contains(e.target) && !navbarMenu.contains(e.target)) {
                navbarMenu.classList.remove('active');
                updateToggleIcon();
            }
        });
    }

    function updateToggleIcon() {
        const toggle = document.querySelector('.navbar-toggle');
        const menu = document.querySelector('.navbar-menu');
        const spans = toggle.querySelectorAll('span');

        if (menu.classList.contains('active')) {
            spans[0].style.transform = 'rotate(45deg) translate(8px, 8px)';
            spans[1].style.opacity = '0';
            spans[2].style.transform = 'rotate(-45deg) translate(7px, -7px)';
        } else {
            spans[0].style.transform = 'none';
            spans[1].style.opacity = '1';
            spans[2].style.transform = 'none';
        }
    }

    // ==================== Accessibility ====================

    function setupAccessibility() {
        // Skip to main content link
        const skipLink = document.createElement('a');
        skipLink.href = '#main-content';
        skipLink.className = 'skip-to-main';
        skipLink.textContent = 'Skip to main content';
        document.body.prepend(skipLink);

        // Keyboard navigation
        document.addEventListener('keydown', (e) => {
            // ESC to close menus
            if (e.key === 'Escape') {
                const menu = document.querySelector('.navbar-menu.active');
                if (menu) {
                    menu.classList.remove('active');
                    updateToggleIcon();
                }
            }

            // Prevent Tab trapping in modals
            if (e.key === 'Tab') {
                handleTabKey(e);
            }
        });
    }

    function handleTabKey(e) {
        const modal = document.querySelector('.modal:not(.hidden)');
        if (!modal) return;

        const focusables = modal.querySelectorAll(
            'button, [href], input, select, textarea, [tabindex]:not([tabindex="-1"])'
        );

        const firstFocusable = focusables[0];
        const lastFocusable = focusables[focusables.length - 1];

        if (e.shiftKey && document.activeElement === firstFocusable) {
            e.preventDefault();
            lastFocusable.focus();
        } else if (!e.shiftKey && document.activeElement === lastFocusable) {
            e.preventDefault();
            firstFocusable.focus();
        }
    }

    // ==================== Analytics & Tracking ====================

    function trackPageView() {
        // Google Analytics (if configured)
        if (window.gtag) {
            gtag('config', 'GA_MEASUREMENT_ID', {
                'page_path': window.location.pathname,
                'page_title': document.title,
            });
        }

        // Custom event tracking
        trackUserInteractions();
    }

    function trackUserInteractions() {
        // Track button clicks
        document.addEventListener('click', (e) => {
            if (e.target.matches('.btn')) {
                const label = e.target.textContent.trim();
                if (window.gtag) {
                    gtag('event', 'button_click', {
                        'button_text': label,
                        'button_class': e.target.className,
                    });
                }
            }

            // Track form submissions
            if (e.target.matches('button[type="submit"]')) {
                const form = e.target.closest('form');
                if (form && window.gtag) {
                    gtag('event', 'form_submit', {
                        'form_id': form.id,
                        'form_name': form.name,
                    });
                }
            }
        });

        // Track external link clicks
        document.addEventListener('click', (e) => {
            if (e.target.matches('a[rel="external"]')) {
                const href = e.target.href;
                if (window.gtag) {
                    gtag('event', 'external_link_click', {
                        'link_url': href,
                        'link_text': e.target.textContent.trim(),
                    });
                }
            }
        });
    }

    // ==================== Performance Monitoring ====================

    function setupPerformanceMonitoring() {
        // Measure page load time
        if (window.performance && performance.timing) {
            window.addEventListener('load', () => {
                const perfData = performance.timing;
                const pageLoadTime = perfData.loadEventEnd - perfData.navigationStart;

                console.log(`Page load time: ${pageLoadTime}ms`);

                if (window.gtag) {
                    gtag('event', 'page_load', {
                        'load_time': pageLoadTime,
                    });
                }
            });
        }

        // Monitor Web Vitals (if available)
        if ('web-vital' in window) {
            // Requires web-vitals library
        }
    }

    // ==================== SEO Enhancements ====================

    function setupSEO() {
        // Dynamic meta tags based on page content
        const updateMetaTags = () => {
            const title = document.title;
            const description = document.querySelector('meta[name="description"]')?.content;

            // Update OG tags dynamically if needed
            document.querySelector('meta[property="og:title"]')?.setAttribute('content', title);
            document.querySelector('meta[property="og:description"]')?.setAttribute('content', description);
        };

        updateMetaTags();

        // Structured data for schema.org
        addStructuredData();
    }

    function addStructuredData() {
        // Organization schema
        const orgSchema = {
            '@context': 'https://schema.org',
            '@type': 'Organization',
            'name': 'ShipMatch AI',
            'url': window.location.origin,
            'logo': `${window.location.origin}/logo.png`,
            'description': 'Smart logistics platform with AI matching',
        };

        const script = document.createElement('script');
        script.type = 'application/ld+json';
        script.textContent = JSON.stringify(orgSchema);
        document.head.appendChild(script);
    }

    // ==================== Utility Functions ====================

    function getAuthToken() {
        return localStorage.getItem('shipmatch_token');
    }

    function isLoggedIn() {
        return !!getAuthToken();
    }

    function handleApiError(error) {
        console.error('API Error:', error);

        if (error.status === 401) {
            // Redirect to login
            window.location.href = '/login';
        } else if (error.status === 403) {
            alert('You do not have permission to access this resource.');
        } else {
            alert(error.message || 'An error occurred. Please try again.');
        }
    }

    // ==================== Lazy Loading ====================

    function setupLazyLoading() {
        if ('IntersectionObserver' in window) {
            const imageObserver = new IntersectionObserver((entries) => {
                entries.forEach((entry) => {
                    if (entry.isIntersecting) {
                        const img = entry.target;
                        if (img.dataset.src) {
                            img.src = img.dataset.src;
                            img.removeAttribute('data-src');
                        }
                        imageObserver.unobserve(img);
                    }
                });
            });

            document.querySelectorAll('img[data-src]').forEach((img) => {
                imageObserver.observe(img);
            });
        }
    }

    // ==================== Dark Mode Support ====================

    function setupDarkMode() {
        const prefersDark = window.matchMedia('(prefers-color-scheme: dark)');

        // Listen for changes
        prefersDark.addEventListener('change', (e) => {
            if (e.matches) {
                document.documentElement.setAttribute('data-theme', 'dark');
            } else {
                document.documentElement.removeAttribute('data-theme');
            }
        });

        // Set initial theme
        if (prefersDark.matches) {
            document.documentElement.setAttribute('data-theme', 'dark');
        }
    }

    // ==================== Export Public API ====================

    return {
        init,
        getAuthToken,
        isLoggedIn,
        handleApiError,
    };
})();

// Initialize when DOM is ready
if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', () => {
        APP.init();
    });
} else {
    APP.init();
}
