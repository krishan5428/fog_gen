<?php
// fogshield/get_vendors.php — from firenex/get_vendors.php (vendor details live in the user's row of
// tbl_fogshield_users). Table and log helper renamed only.
header('Content-Type: application/json');
include("../../common/db.php");
require_once(__DIR__ . '/auth.php');

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    echo json_encode(["status" => false, "code" => 405, "msg" => "Only POST allowed", "data" => null]);
    exit;
}

$authUser = requireUser($con, true);
$usr_id = (string)$authUser['usr_id'];

$sql = "SELECT vendor_name, vendor_email, vendor_mob_no, vendor_address
        FROM tbl_fogshield_users
        WHERE usr_id = ?";

$stmt = sqlsrv_query($con, $sql, [$usr_id]);

if ($stmt && sqlsrv_has_rows($stmt)) {
    $row = sqlsrv_fetch_array($stmt, SQLSRV_FETCH_ASSOC);

    // Check if any vendor field is actually filled
    $hasVendor = !empty($row['vendor_name']) || !empty($row['vendor_email'])
              || !empty($row['vendor_mob_no']) || !empty($row['vendor_address']);

    if ($hasVendor) {
        echo json_encode([
            "status" => true,
            "code"   => 200,
            "msg"    => "Vendor details retrieved",
            "data"   => $row,
            "vendor" => $row,
        ]);
    } else {
        echo json_encode([
            "status" => false,
            "code"   => 404,
            "msg"    => "No vendor details found for this user",
            "data"   => null,
        ]);
    }
} else {
    if ($stmt === false) {
        error_log("get_vendors.php SQL error: " . print_r(sqlsrv_errors(), true));
        require_once(__DIR__ . '/log_helper.php');
        fogshield_log('vendor_get', "ERROR: query failed", ['usr_id' => $usr_id, 'error' => sqlsrv_errors()]);
        echo json_encode([
            "status" => false,
            "code"   => 500,
            "msg"    => "Query failed",
            "data"   => null,
        ]);
    } else {
        echo json_encode([
            "status" => false,
            "code"   => 404,
            "msg"    => "User not found",
            "data"   => null,
        ]);
    }
}

sqlsrv_close($con);
