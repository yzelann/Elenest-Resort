/**
 * Elenest Resort Management System — SweetAlert2 alert utilities
 * Roles: Admin, Manager, Receptionist, Customer
 *
 * Requires SweetAlert2 (Swal global) loaded before this script.
 */
(function (global) {
  'use strict';

  /** @typedef {'success'|'error'|'warning'|'info'} AlertType */

  const CONFIRM_CLASS = {
    success: 'resort-swal-confirm--success',
    error: 'resort-swal-confirm--error',
    warning: 'resort-swal-confirm--warning',
    info: 'resort-swal-confirm--info',
  };

  const DEFAULTS = {
    confirmButtonText: 'OK',
    allowOutsideClick: true,
    allowEscapeKey: true,
    heightAuto: false,
    customClass: {
      popup: 'resort-swal-popup',
      title: 'resort-swal-title',
      htmlContainer: 'resort-swal-text',
      confirmButton: 'resort-swal-confirm',
    },
  };

  /**
   * Core reusable alert — use for any custom title/message.
   * @param {AlertType} type
   * @param {string} title
   * @param {string} message
   * @param {{ confirmText?: string, timer?: number }} [options]
   * @returns {Promise<import('sweetalert2').SweetAlertResult>}
   */
  function showAlert(type, title, message, options = {}) {
    const confirmClass = CONFIRM_CLASS[type] || 'resort-swal-confirm--primary';

    return Swal.fire({
      ...DEFAULTS,
      icon: type,
      title,
      text: message,
      confirmButtonText: options.confirmText || DEFAULTS.confirmButtonText,
      timer: options.timer,
      timerProgressBar: Boolean(options.timer),
      customClass: {
        ...DEFAULTS.customClass,
        confirmButton: `resort-swal-confirm ${confirmClass}`,
      },
    });
  }

  // ─── Authentication ───────────────────────────────────────────────────────

  function showLoginFailed() {
    return showAlert(
      'error',
      'Login Failed',
      'Incorrect password. Please try again.'
    );
  }

  function showAccountNotFound() {
    return showAlert(
      'error',
      'Account Not Found',
      'The username or email you entered does not exist.'
    );
  }

  function showLoginSuccess() {
    return showAlert(
      'success',
      'Welcome Back!',
      'You have successfully logged in.',
      { timer: 2500 }
    );
  }

  // ─── Form validation ──────────────────────────────────────────────────────

  function showMissingFields() {
    return showAlert(
      'warning',
      'Missing Information',
      'Please fill out all required fields.'
    );
  }

  function showInvalidInput() {
    return showAlert(
      'warning',
      'Invalid Input',
      'Please enter valid information.'
    );
  }

  // ─── Booking & payment ────────────────────────────────────────────────────

  function showBookingConfirmed() {
    return showAlert(
      'success',
      'Booking Confirmed',
      'Your reservation has been successfully saved.',
      { timer: 3000 }
    );
  }

  function showPaymentPending() {
    return showAlert(
      'info',
      'Payment Submitted',
      'Waiting for admin verification of your receipt.'
    );
  }

  function showPaymentRejected() {
    return showAlert(
      'error',
      'Payment Rejected',
      'Your payment was rejected. Please upload a valid receipt.'
    );
  }

  // ─── System ───────────────────────────────────────────────────────────────

  function showAccessDenied() {
    return showAlert(
      'error',
      'Access Denied',
      'You do not have permission to access this page.'
    );
  }

  function showSystemError() {
    return showAlert(
      'error',
      'System Error',
      'Something went wrong. Please try again later.'
    );
  }

  /** Named presets for role-agnostic dispatch by key. */
  const ALERT_PRESETS = {
    loginFailed: showLoginFailed,
    accountNotFound: showAccountNotFound,
    loginSuccess: showLoginSuccess,
    missingFields: showMissingFields,
    invalidInput: showInvalidInput,
    bookingConfirmed: showBookingConfirmed,
    paymentPending: showPaymentPending,
    paymentRejected: showPaymentRejected,
    accessDenied: showAccessDenied,
    systemError: showSystemError,
  };

  /**
   * Dispatch a preset alert by key.
   * @param {keyof typeof ALERT_PRESETS} key
   */
  function showPresetAlert(key) {
    const fn = ALERT_PRESETS[key];
    if (!fn) {
      return showSystemError();
    }
    return fn();
  }

  const ResortAlerts = {
    showAlert,
    showPresetAlert,
    // Authentication
    showLoginFailed,
    showAccountNotFound,
    showLoginSuccess,
    // Form validation
    showMissingFields,
    showInvalidInput,
    // Booking & payment
    showBookingConfirmed,
    showPaymentPending,
    showPaymentRejected,
    // System
    showAccessDenied,
    showSystemError,
    ALERT_PRESETS,
  };

  global.ResortAlerts = ResortAlerts;
})(typeof window !== 'undefined' ? window : globalThis);
