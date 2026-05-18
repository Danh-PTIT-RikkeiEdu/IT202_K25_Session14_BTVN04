-- Phần A: Phân tích & Đề xuất đa giải pháp
-- Định nghĩa I/O: 
-- Gồm 2 tham số đầu vào (Input: p_patient_id dạng INT, p_payment_amount dạng DECIMAL) 
-- 1 thông báo kết quả trả về đầu ra (Output: Dạng chuỗi).

-- Chiến lược 1 cho cập nhật ngay và dựa vào ROLLBACK khi DB báo lỗi hệ thống
-- Chiến lược 2 chủ động kiểm tra logic (balance < amount) trước để chặn và dùng SIGNAL SQLSTATE ngắt giao dịch sớm.

-- Chiến lược 1 dễ viết nhưng làm giảm hiệu năng do tốn tài nguyên ghi log khi xảy ra rollback
-- Chọn Chiến lược 2 tối ưu hơn vì ngăn chặn lỗi từ đầu, bảo vệ toàn vẹn dữ liệu hiệu quả và tốc độ xử lý nhanh hơn.

-- Phần B: Thiết kế & Triển khai
-- khởi tạo thủ tục lưu trữ
drop procedure if exists purcharge_1click;
delimiter //

create procedure purcharge_1click 
	(p_patient_id int, p_payment_amount decimal(18, 2))
    
begin 
	-- truyền tra giá tiền hiện tại
	declare current_balance decimal(18, 2);
    
    -- truyền ví không bị khóa 
    declare is_status_active varchar(20);
    
	select status into is_status_active from Wallets 
	where p_patient_id = patient_id and status = 'Active';
		
	select balance into current_balance from Wallets 
	where p_patient_id = patient_id;
		
	-- nếu số tiền thanh toán lớn hơn số dư báo lỗi
	if current_balance < p_payment_amount then 
		signal sqlstate '45000' set message_text = 'Số dư không đủ để thanh toán';
        
	-- nếu số dư bé hơn 0 báo lỗi 
	elseif p_payment_amount < 0 then 
		signal sqlstate '45000' set message_text = 'Số tiền muốn thanh toán không được âm';
	else
		start transaction;
			update Wallets
			set balance = balance - p_payment_amount
			where patient_id = p_patient_id;
					
			update Patient_Invoices
			set total_due = total_due - p_payment_amount
			where patient_id = p_patient_id;
					
			select 'Đã  thanh toán thành công' as Done;
		commit;
	end if;
end //

delimiter ;

select * from Wallets;
select * from Patient_Invoices;
call purcharge_1click(1, 200000); -- hợp lệ
call purcharge_1click(1, 500000); -- Chặn lỗi khi số dư ví không đủ
call purcharge_1click(1, -500000); -- Bẫy lỗi dữ liệu khi truyền vào số tiền thanh toán là số âm 