%dw 2.0
/**
 * Funciones comunes de crm-clientes-exp-api (I-03 Salesforce - ACL).
 * Uso: import * from dwl::Common
 */

/** Enmascara un dato sensible dejando visibles los 3 ultimos caracteres (RNF-08). */
fun mask(value) = do {
    var v = (value default "") as String
    ---
    if (sizeOf(v) <= 3) "***"
    else (v[0 to -4] replace /./ with "*") ++ v[-3 to -1]
}

/** Bloque meta de toda respuesta (exito y error), I-03 4.3.1 y 5.1.1. */
fun buildMeta(orgRut, rqDateTime, transactionId, version) = {
    "_clienteId": orgRut,
    "_msgId": uuid(),
    "_rqDateTime": rqDateTime default (now() as String {format: "yyyy-MM-dd'T'HH:mm:ss"}),
    "_transactionId": transactionId,
    "_version": version
}

/** pagination del ACL (page desde 0) -> _pagination I-03 (page desde 1). */
fun toPagination(aclPagination, requestedPage, requestedSize) = {
    page: if (aclPagination.page?) (aclPagination.page as Number) + 1 else requestedPage,
    size: aclPagination.size default requestedSize,
    length: aclPagination.totalElements default 0
}

/** medio-pago I-03 -> paymentMethods ACL. */
var medioPagoAcl = { CREDITO: "C", DEBITO: "D", PREPAGO: "P" }

fun errorInfo(status, code, title, detalle, parameter = null) =
    { status: status, code: code, title: title, detalle: detalle, parameter: parameter }

/** Traduce la respuesta de error del ACL al catalogo de errores del I-03 (5.2). */
fun fromAclError(aclStatus, body) = do {
    var s = (aclStatus default 500) as Number
    var aclErr = if (body is Object) (body.errors[0] default {}) else {}
    var pointer = (aclErr.source.pointer default "") as String
    ---
    if (s == 404)
        errorInfo(404, "CUSTOMER_NOT_FOUND", "El cliente no existe en el sistema de origen.", "Verifique el RUT del cliente.")
    else if (s == 400 and (pointer contains "documentNumber"))
        errorInfo(400, "BAD_REQUEST", "Dato con formato inválido.", "El RUT del cliente no cumple el formato del sistema de origen.", "clienteId")
    else if (s == 422)
        errorInfo(422, "INVALID_DATE_RANGE", "Rango de fechas inválido.", "La fecha final debe ser igual o posterior a la inicial y estar a no más de 31 días.", "fecha-fin")
    else if (s == 401 or s == 403)
        errorInfo(500, "INTERNAL_ERROR", "No fue posible consultar.", "Intente nuevamente. Si persiste, contacte a soporte.")
    else if (s == 429 or s == 503)
        errorInfo(500, "ORIGIN_UNAVAILABLE", "El sistema de origen no está disponible.", "Intente nuevamente en unos minutos.")
    else if (s == 504)
        errorInfo(500, "ORIGIN_TIMEOUT", "La consulta tardó demasiado.", "Intente nuevamente.")
    else
        errorInfo(500, "ORIGIN_ERROR", "El sistema de origen informó un problema.", "Intente nuevamente.")
}

/** Traduce un APIKIT:BAD_REQUEST a 400 BAD_REQUEST o 422 VALUE_NOT_ALLOWED (medio-pago). */
fun fromApikitBadRequest(description) = do {
    var desc = (description default "") as String
    var found = desc scan /(?:query|uri|header) parameter ([A-Za-z0-9_\-]+)/
    var param = if (isEmpty(found)) null else found[0][1]
    ---
    if (param == "medio-pago" and not (desc contains "Required"))
        errorInfo(422, "VALUE_NOT_ALLOWED", "Valor no permitido.", "medio-pago admite CREDITO, DEBITO o PREPAGO.", param)
    else if (desc contains "Required")
        errorInfo(400, "BAD_REQUEST", "Falta un dato obligatorio.", "El parámetro " ++ (param default "indicado") ++ " es obligatorio.", param)
    else
        errorInfo(400, "BAD_REQUEST", "Dato con formato inválido.", "Revise el formato del parámetro " ++ (param default "indicado") ++ ".", param)
}
