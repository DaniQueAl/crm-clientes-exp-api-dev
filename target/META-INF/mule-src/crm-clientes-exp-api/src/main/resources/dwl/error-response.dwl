%dw 2.0
import * from dwl::Common
output application/json skipNullOn="everywhere"
var e = vars.errorInfo default errorInfo(500, "INTERNAL_ERROR", "No fue posible consultar.", "Intente nuevamente.")
---
{
    meta: buildMeta(p('meta.clienteId'), vars.rqDateTime, correlationId, p('api.fullVersion')),
    errors: [{
        status: e.status,
        code: e.code,
        title: e.title,
        detalle: e.detalle,
        source: if (e.parameter != null) { parameter: e.parameter } else null
    }]
}
