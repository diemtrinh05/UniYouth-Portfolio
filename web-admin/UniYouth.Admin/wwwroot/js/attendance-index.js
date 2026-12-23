(function () {
    'use strict';

    function getExportFileName() {
        const script = document.currentScript || document.querySelector('script[data-attendance-export-file-name]');
        return script?.getAttribute('data-attendance-export-file-name') || 'DanhSachDiemDanh.csv';
    }

    const exportFileName = getExportFileName();

    function initializeTooltips() {
        document
            .querySelectorAll('[data-bs-toggle="tooltip"]')
            .forEach((element) => bootstrap.Tooltip.getOrCreateInstance(element));
    }

    function exportAttendanceCsv() {
        const table = document.getElementById('attendancesTable');
        if (!table) {
            return;
        }

        const csv = [];
        const rows = table.querySelectorAll('tr');

        rows.forEach((row) => {
            const csvRow = [];
            row.querySelectorAll('td, th').forEach((col) => {
                csvRow.push(window.formatUniYouthCsvCell(col.innerText));
            });
            csv.push(csvRow.join(','));
        });

        const blob = new Blob([`\ufeff${csv.join('\n')}`], { type: 'text/csv;charset=utf-8;' });
        const link = document.createElement('a');
        const url = URL.createObjectURL(blob);

        link.setAttribute('href', url);
        link.setAttribute('download', exportFileName);
        link.style.visibility = 'hidden';

        document.body.appendChild(link);
        link.click();
        document.body.removeChild(link);
        URL.revokeObjectURL(url);
    }

    function initializeExportButton() {
        document.querySelectorAll('[data-attendance-export="true"]').forEach((button) => {
            button.addEventListener('click', exportAttendanceCsv);
        });
    }

    function initializeMonitor() {
        const monitor = document.querySelector('[data-attendance-monitor]');
        if (!monitor) {
            return;
        }

        const button = monitor.querySelector('[data-monitor-refresh]');
        const status = monitor.querySelector('[data-monitor-status]');
        const countFormat = new Intl.NumberFormat('vi-VN');
        const rateFormat = new Intl.NumberFormat('vi-VN', {
            style: 'percent', minimumFractionDigits: 1, maximumFractionDigits: 1,
        });
        const timeFormat = new Intl.DateTimeFormat('vi-VN', { timeStyle: 'medium' });
        let ongoing = monitor.dataset.ongoing === 'true';
        let pending = false;
        let timer;

        function schedule() {
            window.clearTimeout(timer);
            if (ongoing && !pending && !document.hidden) {
                timer = window.setTimeout(refresh, 30000);
            }
        }

        async function refresh() {
            if (pending || document.hidden) {
                return;
            }

            pending = true;
            button.disabled = true;
            try {
                const response = await fetch(monitor.dataset.attendanceMonitor, {
                    cache: 'no-store', headers: { Accept: 'application/json' },
                    signal: AbortSignal.timeout(8000),
                });
                if (response.redirected || response.status === 401 || response.status === 403) {
                    ongoing = false;
                    status.textContent = 'Phiên đăng nhập hoặc quyền truy cập đã thay đổi. Tải lại trang để tiếp tục.';
                    return;
                }
                if (!response.ok) {
                    throw new Error('Attendance snapshot unavailable');
                }
                const snapshot = await response.json();
                for (const field of monitor.querySelectorAll('[data-monitor-value]')) {
                    const key = field.dataset.monitorValue;
                    field.textContent = key === 'attendanceRate'
                        ? rateFormat.format(snapshot[key] / 100)
                        : countFormat.format(snapshot[key]);
                }
                ongoing = snapshot.isOngoing;
                status.textContent = 'Đã cập nhật lúc ' + timeFormat.format(new Date()) +
                    (ongoing ? '. Tự cập nhật sau 30 giây.' : '. Sự kiện hiện không diễn ra.');
            } catch {
                status.textContent = 'Chưa cập nhật được. Số liệu đang hiển thị có thể đã cũ.';
            } finally {
                pending = false;
                button.disabled = false;
                schedule();
            }
        }

        button.hidden = false;
        button.addEventListener('click', refresh);
        document.addEventListener('visibilitychange', () => {
            if (!ongoing || pending || document.hidden) {
                schedule();
                return;
            }
            void refresh();
        });
        schedule();
    }

    function autoDismissAlerts() {
        window.setTimeout(() => {
            document.querySelectorAll('.alert-dismissible').forEach((alert) => {
                bootstrap.Alert.getOrCreateInstance(alert).close();
            });
        }, 5000);
    }

    document.addEventListener('DOMContentLoaded', () => {
        initializeTooltips();
        initializeExportButton();
        initializeMonitor();
        autoDismissAlerts();
    });
})();
