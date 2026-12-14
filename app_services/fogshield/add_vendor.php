<?php
// fogshield/add_vendor.php — from firenex/add_vendor.php (vendor details live in the user's row of
// tbl_fogshield_users). Table and log helper renamed only.
header('Content-Type: application/json');
include("../../common/db.php");
require_once(__DIR__ . '/log_helper.php');
require_once(__DIR__ . '/auth.php');

function logToFile($message, $data = []) {
    $timestamp = date('Y-m-d H:i:s');
    $logEntry = "[$timestamp] $message\n";
    if (!empty($data)) {
        $logEntry .= "Data: " . json_encode($data, JSON_PRETTY_PRINT) . "\n";
    }
    $logEntry .= str_repeat('-', 80) . "\n";
    fogshield_log_write('vendor_add', $logEntry);
}

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    echo json_encode(["status" => false, "code" => 405, "msg" => "Only POST allowed", "data" => null]);
    exit;
}

$authUser       = requireUser($con, true);
$usr_id         = (string)$authUser['usr_id'];
$vendor_name    = $_POST['vendor_name']    ?? '';
$vendor_email   = $_POST['vendor_email']   ?? '';
// Accept both param names for mobile
$vendor_mob_no  = $_POST['vendor_mob_no']  ?? ($_POST['vendor_mobile'] ?? '');
$vendor_address = $_POST['vendor_address'] ?? '';

logToFile("Add vendor attempt", [
    'usr_id'         => $usr_id,
    'vendor_name'    => $vendor_name,
    'vendor_email'   => $vendor_email,
    'vendor_mob_no'  => $vendor_mob_no,
    'vendor_address' => $vendor_address,
]);

$sql = "UPDATE tbl_fogshield_users 
        SET vendor_name = ?, vendor_email = ?, vendor_mob_no = ?, vendor_address = ? 
        WHERE usr_id = ?";
$params = [$vendor_name, $vendor_email, $vendor_mob_no, $vendor_address, $usr_id];

$stmt = sqlsrv_query($con, $sql, $params);

if ($stmt) {
    $affected = sqlsrv_rows_affected($stmt);
    logToFile("Vendor updated", ['usr_id' => $usr_id, 'rows_affected' => $affected]);
    if ($affected > 0) {
        fogshield_audit($con, (int)$usr_id, null, 'add_vendor', 'ok');
        echo json_encode(["status" => true, "code" => 200, "msg" => "Vendor details updated successfully", "data" => null]);
    } else {
        echo json_encode(["status" => false, "code" => 404, "msg" => "No user found with this usr_id", "data" => null]);
    }
} else {
    $err = sqlsrv_errors();
    logToFile("ERROR: Vendor update failed", ['usr_id' => $usr_id, 'error' => $err]);
    echo json_encode(["status" => false, "code" => 500, "msg" => "Update failed", "data" => null]);
}

sqlsrv_close($con);
