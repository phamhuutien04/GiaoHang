/**
 * ShipMatch AI - Authentication Module
 * Handles login, registration, and auth state management
 */

const AUTH_MODULE = (() => {
    const API_BASE = 'http://localhost:3000/api';
    const TOKEN_KEY = 'shipmatch_token';
    const USER_KEY = 'shipmatch_user';

    // Configuration
    const config = {
        passwordRegex: /^(?=.*[A-Z])(?=.*[a-z])(?=.*\d)(?=.*[@$!%*?&])[A-Za-z\d@$!%*?&]{8,72}$/,
        phoneRegex: /^[+0-9() .-]{8,24}$/,
        emailRegex: /^[^\s@]+@[^\s@]+\.[^\s@]+$/,
    };

    // ==================== DOM Elements ====================

    const loginForm = document.getElementById('login-form');
    const registerForm = document.getElementById('register-form');
    const authContainer = document.getElementById('auth-container');

    // ==================== Public Methods ====================

    function init() {
        setupEventListeners();
        handlePageNavigation();
        restoreAuthState();
    }

    function showLoginForm() {
        authContainer.style.display = 'block';
        loginForm.style.display = 'block';
        registerForm.style.display = 'none';
        window.scrollTo(0, authContainer.offsetTop - 100);
    }

    function showRegisterForm() {
        authContainer.style.display = 'block';
        registerForm.style.display = 'block';
        loginForm.style.display = 'none';
        window.scrollTo(0, authContainer.offsetTop - 100);
    }

    function hideAuthForms() {
        authContainer.style.display = 'none';
        loginForm.style.display = 'none';
        registerForm.style.display = 'none';
    }

    function getToken() {
        return localStorage.getItem(TOKEN_KEY);
    }

    function getUser() {
        const user = localStorage.getItem(USER_KEY);
        return user ? JSON.parse(user) : null;
    }

    function isAuthenticated() {
        return !!getToken();
    }

    function logout() {
        localStorage.removeItem(TOKEN_KEY);
        localStorage.removeItem(USER_KEY);
        hideAuthForms();
        window.location.href = '/';
    }

    // ==================== Event Listeners ====================

    function setupEventListeners() {
        // Form submissions
        if (loginForm) {
            loginForm.addEventListener('submit', handleLoginSubmit);
        }

        if (registerForm) {
            registerForm.addEventListener('submit', handleRegisterSubmit);
        }

        // Navigation links
        document.addEventListener('click', (e) => {
            if (e.target.matches('a[href="/login"]')) {
                e.preventDefault();
                showLoginForm();
            }
            if (e.target.matches('a[href="/register"]')) {
                e.preventDefault();
                showRegisterForm();
            }
        });

        // Password visibility toggle
        document.addEventListener('change', (e) => {
            if (e.target.matches('.password-toggle')) {
                const input = e.target.parentElement.querySelector('input[type="password"], input[type="text"]');
                if (input) {
                    input.type = e.target.checked ? 'text' : 'password';
                }
            }
        });
    }

    function handlePageNavigation() {
        // Check URL for auth pages
        const path = window.location.pathname;
        if (path === '/login') {
            showLoginForm();
        } else if (path === '/register') {
            showRegisterForm();
        } else if (path === '/forgot-password') {
            showForgotPasswordForm();
        }
    }

    // ==================== Form Handlers ====================

    async function handleLoginSubmit(e) {
        e.preventDefault();

        const email = document.getElementById('login-email').value.trim().toLowerCase();
        const password = document.getElementById('login-password').value;

        // Validation
        if (!validateEmail(email)) {
            showError('login-email', 'Email không hợp lệ.');
            return;
        }

        if (!password || password.length > 72) {
            showError('login-password', 'Mật khẩu không hợp lệ.');
            return;
        }

        const button = loginForm.querySelector('button[type="submit"]');
        const originalText = button.textContent;
        button.disabled = true;
        button.textContent = 'Đang đăng nhập...';

        try {
            const response = await fetch(`${API_BASE}/auth/login`, {
                method: 'POST',
                headers: {
                    'Content-Type': 'application/json',
                },
                body: JSON.stringify({ email, password }),
            });

            const data = await response.json();

            if (!response.ok) {
                throw new Error(data.message || 'Đăng nhập không thành công.');
            }

            // Store token and user
            localStorage.setItem(TOKEN_KEY, data.token);
            localStorage.setItem(USER_KEY, JSON.stringify(data.user));

            showSuccess('Đăng nhập thành công! Chuyển hướng...');
            setTimeout(() => {
                window.location.href = '/dashboard';
            }, 1500);
        } catch (error) {
            showAlert('error', error.message);
        } finally {
            button.disabled = false;
            button.textContent = originalText;
        }
    }

    async function handleRegisterSubmit(e) {
        e.preventDefault();

        const formData = {
            fullName: document.getElementById('fullName').value.trim(),
            email: document.getElementById('register-email').value.trim().toLowerCase(),
            password: document.getElementById('register-password').value,
            phone: document.getElementById('phone').value.trim(),
            addressLine: document.getElementById('addressLine').value.trim(),
            ward: document.getElementById('ward').value.trim(),
            province: document.getElementById('province').value.trim(),
            addressNote: document.getElementById('addressNote').value.trim(),
            provinceCode: 1,
            wardCode: 1,
        };

        // Validation
        let hasError = false;

        if (!formData.fullName || formData.fullName.length > 120) {
            showError('fullName', 'Tên không hợp lệ (1-120 ký tự).');
            hasError = true;
        }

        if (!validateEmail(formData.email)) {
            showError('register-email', 'Email không hợp lệ.');
            hasError = true;
        }

        if (!validatePassword(formData.password)) {
            showError('register-password', 'Mật khẩu phải chứa chữ hoa, chữ thường, số và ký tự đặc biệt.');
            hasError = true;
        }

        if (!config.phoneRegex.test(formData.phone)) {
            showError('phone', 'Số điện thoại không hợp lệ.');
            hasError = true;
        }

        if (!formData.addressLine || formData.addressLine.length > 255) {
            showError('addressLine', 'Địa chỉ không hợp lệ (1-255 ký tự).');
            hasError = true;
        }

        if (!formData.ward || formData.ward.length > 100) {
            showError('ward', 'Phường/Xã không hợp lệ (1-100 ký tự).');
            hasError = true;
        }

        if (!formData.province || formData.province.length > 100) {
            showError('province', 'Tỉnh/Thành phố không hợp lệ (1-100 ký tự).');
            hasError = true;
        }

        if (!document.getElementById('terms').checked) {
            showError('terms', 'Bạn phải đồng ý với Điều khoản dịch vụ.');
            hasError = true;
        }

        if (hasError) return;

        const button = registerForm.querySelector('button[type="submit"]');
        const originalText = button.textContent;
        button.disabled = true;
        button.textContent = 'Đang tạo tài khoản...';

        try {
            const response = await fetch(`${API_BASE}/auth/register`, {
                method: 'POST',
                headers: {
                    'Content-Type': 'application/json',
                },
                body: JSON.stringify(formData),
            });

            const data = await response.json();

            if (!response.ok) {
                throw new Error(data.message || 'Đăng ký không thành công.');
            }

            // Store token and user
            localStorage.setItem(TOKEN_KEY, data.token);
            localStorage.setItem(USER_KEY, JSON.stringify(data.user));

            showSuccess('Tài khoản tạo thành công! Chuyển hướng...');
            setTimeout(() => {
                window.location.href = '/dashboard';
            }, 1500);
        } catch (error) {
            showAlert('error', error.message);
        } finally {
            button.disabled = false;
            button.textContent = originalText;
        }
    }

    // ==================== Validation ====================

    function validateEmail(email) {
        return config.emailRegex.test(email) && email.length <= 254;
    }

    function validatePassword(password) {
        return password.length >= 8 && 
               password.length <= 72 && 
               config.passwordRegex.test(password);
    }

    // ==================== UI Helpers ====================

    function showError(fieldId, message) {
        const field = document.getElementById(fieldId);
        if (!field) return;

        const errorElement = document.getElementById(`${fieldId}-error`);
        if (errorElement) {
            errorElement.textContent = message;
        }

        field.parentElement.classList.add('form-input-error');

        // Remove error on input
        field.addEventListener('input', () => {
            field.parentElement.classList.remove('form-input-error');
            if (errorElement) {
                errorElement.textContent = '';
            }
        }, { once: true });
    }

    function showSuccess(message) {
        showAlert('success', message);
    }

    function showAlert(type, message) {
        // Remove existing alerts
        const existing = document.querySelectorAll('.alert');
        existing.forEach(alert => alert.remove());

        // Create alert element
        const alert = document.createElement('div');
        alert.className = `alert alert-${type}`;
        alert.textContent = message;
        alert.style.position = 'fixed';
        alert.style.top = '80px';
        alert.style.left = '50%';
        alert.style.transform = 'translateX(-50%)';
        alert.style.zIndex = '10000';
        alert.style.maxWidth = '500px';
        alert.style.width = '90%';

        document.body.appendChild(alert);

        // Auto remove after 5 seconds
        setTimeout(() => {
            alert.style.opacity = '0';
            alert.style.transition = 'opacity 0.3s ease-out';
            setTimeout(() => alert.remove(), 300);
        }, 5000);
    }

    function restoreAuthState() {
        // Check if user has token
        if (isAuthenticated()) {
            const user = getUser();
            // Could update UI to show logged-in state
        }
    }

    function showForgotPasswordForm() {
        // TODO: Implement forgot password form
    }

    // ==================== API Methods ====================

    async function makeAuthRequest(endpoint, method = 'GET', body = null) {
        const token = getToken();
        const headers = {
            'Content-Type': 'application/json',
        };

        if (token) {
            headers['Authorization'] = `Bearer ${token}`;
        }

        const options = {
            method,
            headers,
        };

        if (body) {
            options.body = JSON.stringify(body);
        }

        const response = await fetch(`${API_BASE}${endpoint}`, options);
        const data = await response.json();

        if (!response.ok) {
            if (response.status === 401) {
                // Token expired or invalid
                logout();
                throw new Error('Session expired. Please login again.');
            }
            throw new Error(data.message || 'Request failed.');
        }

        return data;
    }

    async function getCurrentUser() {
        try {
            const data = await makeAuthRequest('/auth/me');
            localStorage.setItem(USER_KEY, JSON.stringify(data.user));
            return data.user;
        } catch (error) {
            console.error('Failed to fetch current user:', error);
            return null;
        }
    }

    // ==================== Export Public API ====================

    return {
        init,
        showLoginForm,
        showRegisterForm,
        hideAuthForms,
        getToken,
        getUser,
        isAuthenticated,
        logout,
        makeAuthRequest,
        getCurrentUser,
        validateEmail,
        validatePassword,
    };
})();

// Initialize when DOM is ready
if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', () => {
        AUTH_MODULE.init();
    });
} else {
    AUTH_MODULE.init();
}
