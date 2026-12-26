///|
/// HTTP reason names and detail text from http-reasons@0.1.0
/// (Apache-2.0), a pinned dependency of postman-collection 5.3.1.
/// Source SHA-256: 810a2ba346c9c4b94a821adcc89129a0c4a1626580f18d9419938634c5677df1

///|
fn http_reason(code : Int32?) -> String? {
  match code {
    Some(100) => Some("Continue")
    Some(101) => Some("Switching Protocols")
    Some(102) => Some("Processing (WebDAV) (RFC 2518)")
    Some(103) => Some("Checkpoint")
    Some(122) => Some("Request-URI too long")
    Some(200) => Some("OK")
    Some(201) => Some("Created")
    Some(202) => Some("Accepted")
    Some(203) => Some("Non-Authoritative Information (since HTTP/1.1)")
    Some(204) => Some("No Content")
    Some(205) => Some("Reset Content")
    Some(206) => Some("Partial Content")
    Some(207) => Some("Multi-Status (WebDAV) (RFC 4918)")
    Some(208) => Some("Already Reported (WebDAV) (RFC 5842)")
    Some(226) => Some("IM Used (RFC 3229)")
    Some(300) => Some("Multiple Choices")
    Some(301) => Some("Moved Permanently")
    Some(302) => Some("Found")
    Some(303) => Some("See Other")
    Some(304) => Some("Not Modified")
    Some(305) => Some("Use Proxy (since HTTP/1.1)")
    Some(306) => Some("Switch Proxy")
    Some(307) => Some("Temporary Redirect (since HTTP/1.1)")
    Some(308) => Some("Resume Incomplete")
    Some(400) => Some("Bad Request")
    Some(401) => Some("Unauthorized")
    Some(402) => Some("Payment Required")
    Some(403) => Some("Forbidden")
    Some(404) => Some("Not Found")
    Some(405) => Some("Method Not Allowed")
    Some(406) => Some("Not Acceptable")
    Some(407) => Some("Proxy Authentication Required")
    Some(408) => Some("Request Timeout")
    Some(409) => Some("Conflict")
    Some(410) => Some("Gone")
    Some(411) => Some("Length Required")
    Some(412) => Some("Precondition Failed")
    Some(413) => Some("Request Entity Too Large")
    Some(414) => Some("Request-URI Too Long")
    Some(415) => Some("Unsupported Media Type")
    Some(416) => Some("Requested Range Not Satisfiable")
    Some(417) => Some("Expectation Failed")
    Some(418) => Some("I'm a teapot (RFC 2324)")
    Some(422) => Some("Unprocessable Entity (WebDAV) (RFC 4918)")
    Some(423) => Some("Locked (WebDAV) (RFC 4918)")
    Some(424) => Some("Failed Dependency (WebDAV) (RFC 4918)")
    Some(425) => Some("Unordered Collection (RFC 3648)")
    Some(426) => Some("Upgrade Required (RFC 2817)")
    Some(428) => Some("Precondition Required")
    Some(429) => Some("Too Many Requests")
    Some(431) => Some("Request Header Fields Too Large")
    Some(444) => Some("No Response")
    Some(449) => Some("Retry With")
    Some(450) => Some("Blocked by Windows Parental Controls")
    Some(499) => Some("Client Closed Request")
    Some(500) => Some("Internal Server Error")
    Some(501) => Some("Not Implemented")
    Some(502) => Some("Bad Gateway")
    Some(503) => Some("Service Unavailable")
    Some(504) => Some("Gateway Timeout")
    Some(505) => Some("HTTP Version Not Supported")
    Some(506) => Some("Variant Also Negotiates (RFC 2295)")
    Some(507) => Some("Insufficient Storage (WebDAV) (RFC 4918)")
    Some(508) => Some("Loop Detected (WebDAV) (RFC 5842)")
    Some(509) => Some("Bandwidth Limit Exceeded (Apache bw/limited extension)")
    Some(510) => Some("Not Extended (RFC 2774)")
    Some(511) => Some("Network Authentication Required")
    Some(598) => Some("Network read timeout error")
    Some(599) => Some("Network connect timeout error[23]")
    _ => None
  }
}

///|
fn http_detail(code : Int32?) -> String {
  match code {
    Some(100) =>
      "This means that the server has received the request headers, and that the client should proceed to send the request body (in the case of a request for which a body needs to be sent; for example, a POST request). If the request body is large, sending it to a server when a request has already been rejected based upon inappropriate headers is inefficient. To have a server check if the request could be accepted based on the request's headers alone, a client must send Expect: 100-continue as a header in its initial request and check if a 100 Continue status code is received in response before continuing (or receive 417 Expectation Failed and not continue)."
    Some(101) =>
      "This means the requester has asked the server to switch protocols and the server is acknowledging that it will do so."
    Some(102) =>
      "As a WebDAV request may contain many sub-requests involving file operations, it may take a long time to complete the request. This code indicates that the server has received and is processing the request, but no response is available yet. This prevents the client from timing out and assuming the request was lost."
    Some(103) =>
      "This code is used in the Resumable HTTP Requests Proposal to resume aborted PUT or POST requests."
    Some(122) =>
      "This is a non-standard IE7-only code which means the URI is longer than a maximum of 2083 characters."
    Some(200) =>
      "Standard response for successful HTTP requests. The actual response will depend on the request method used. In a GET request, the response will contain an entity corresponding to the requested resource. In a POST request the response will contain an entity describing or containing the result of the action."
    Some(201) =>
      "The request has been fulfilled and resulted in a new resource being created."
    Some(202) =>
      "The request has been accepted for processing, but the processing has not been completed. The request might or might not eventually be acted upon, as it might be disallowed when processing actually takes place."
    Some(203) =>
      "The server successfully processed the request, but is returning information that may be from another source."
    Some(204) =>
      "The server successfully processed the request, but is not returning any content."
    Some(205) =>
      "The server successfully processed the request, but is not returning any content. Unlike a 204 response, this response requires that the requester reset the document view."
    Some(206) =>
      "The server is delivering only part of the resource due to a range header sent by the client. The range header is used by tools like wget to enable resuming of interrupted downloads, or split a download into multiple simultaneous streams"
    Some(207) =>
      "The message body that follows is an XML message and can contain a number of separate response codes, depending on how many sub-requests were made."
    Some(208) =>
      "The members of a DAV binding have already been enumerated in a previous reply to this request, and are not being included again."
    Some(226) =>
      "The server has fulfilled a GET request for the resource, and the response is a representation of the result of one or more instance-manipulations applied to the current instance. "
    Some(300) =>
      "Indicates multiple options for the resource that the client may follow. It, for instance, could be used to present different format options for video, list files with different extensions, or word sense disambiguation."
    Some(301) =>
      "This and all future requests should be directed to the given URI."
    Some(302) =>
      "This is an example of industrial practice contradicting the standard. HTTP/1.0 specification (RFC 1945) required the client to perform a temporary redirect (the original describing phrase was \"Moved Temporarily\"), but popular browsers implemented 302 with the functionality of a 303. Therefore, HTTP/1.1 added status codes 303 and 307 to distinguish between the two behaviours. However, some Web applications and frameworks use the 302 status code as if it were the 303."
    Some(303) =>
      "The response to the request can be found under another URI using a GET method. When received in response to a POST (or PUT/DELETE), it should be assumed that the server has received the data and the redirect should be issued with a separate GET message."
    Some(304) =>
      "Indicates the resource has not been modified since last requested. Typically, the HTTP client provides a header like the If-Modified-Since header to provide a time against which to compare. Using this saves bandwidth and reprocessing on both the server and client, as only the header data must be sent and received in comparison to the entirety of the page being re-processed by the server, then sent again using more bandwidth of the server and client."
    Some(305) =>
      "Many HTTP clients (such as Mozilla and Internet Explorer) do not correctly handle responses with this status code, primarily for security reasons."
    Some(306) =>
      "No longer used. Originally meant \"Subsequent requests should use the specified proxy.\""
    Some(307) =>
      "In this occasion, the request should be repeated with another URI, but future requests can still use the original URI. In contrast to 303, the request method should not be changed when reissuing the original request. For instance, a POST request must be repeated using another POST request."
    Some(308) =>
      "This code is used in the Resumable HTTP Requests Proposal to resume aborted PUT or POST requests."
    Some(400) => "The request cannot be fulfilled due to bad syntax."
    Some(401) =>
      "Similar to 403 Forbidden, but specifically for use when authentication is possible but has failed or not yet been provided. The response must include a WWW-Authenticate header field containing a challenge applicable to the requested resource."
    Some(402) =>
      "Reserved for future use. The original intention was that this code might be used as part of some form of digital cash or micropayment scheme, but that has not happened, and this code is not usually used. As an example of its use, however, Apple's MobileMe service generates a 402 error (\"httpStatusCode:402\" in the Mac OS X Console log) if the MobileMe account is delinquent."
    Some(403) =>
      "The request was a legal request, but the server is refusing to respond to it. Unlike a 401 Unauthorized response, authenticating will make no difference."
    Some(404) =>
      "The requested resource could not be found but may be available again in the future. Subsequent requests by the client are permissible."
    Some(405) =>
      "A request was made of a resource using a request method not supported by that resource; for example, using GET on a form which requires data to be presented via POST, or using PUT on a read-only resource."
    Some(406) =>
      "The requested resource is only capable of generating content not acceptable according to the Accept headers sent in the request."
    Some(407) => "The client must first authenticate itself with the proxy."
    Some(408) =>
      "The server timed out waiting for the request. According to W3 HTTP specifications: \"The client did not produce a request within the time that the server was prepared to wait. The client MAY repeat the request without modifications at any later time.\""
    Some(409) =>
      "Indicates that the request could not be processed because of conflict in the request, such as an edit conflict."
    Some(410) =>
      "Indicates that the resource requested is no longer available and will not be available again. This should be used when a resource has been intentionally removed and the resource should be purged. Upon receiving a 410 status code, the client should not request the resource again in the future. Clients such as search engines should remove the resource from their indices. Most use cases do not require clients and search engines to purge the resource, and a \"404 Not Found\" may be used instead."
    Some(411) =>
      "The request did not specify the length of its content, which is required by the requested resource."
    Some(412) =>
      "The server does not meet one of the preconditions that the requester put on the request."
    Some(413) =>
      "The request is larger than the server is willing or able to process."
    Some(414) => "The URI provided was too long for the server to process."
    Some(415) =>
      "The request entity has a media type which the server or resource does not support. For example, the client uploads an image as image/svg+xml, but the server requires that images use a different format."
    Some(416) =>
      "The client has asked for a portion of the file, but the server cannot supply that portion. For example, if the client asked for a part of the file that lies beyond the end of the file."
    Some(417) =>
      "The server cannot meet the requirements of the Expect request-header field."
    Some(418) =>
      "This code was defined in 1998 as one of the traditional IETF April Fools' jokes, in RFC 2324, Hyper Text Coffee Pot Control Protocol, and is not expected to be implemented by actual HTTP servers. However, known implementations do exist."
    Some(422) =>
      "The request was well-formed but was unable to be followed due to semantic errors."
    Some(423) => "The resource that is being accessed is locked."
    Some(424) =>
      "The request failed due to failure of a previous request (e.g. a PROPPATCH)."
    Some(425) =>
      "Defined in drafts of \"WebDAV Advanced Collections Protocol\",[14] but not present in \"Web Distributed Authoring and Versioning (WebDAV) Ordered Collections Protocol\".[15]"
    Some(426) =>
      "The client should switch to a different protocol such as TLS/1.0."
    Some(428) =>
      "The origin server requires the request to be conditional. Intended to prevent \"the 'lost update' problem, where a client GETs a resource's state, modifies it, and PUTs it back to the server, when meanwhile a third party has modified the state on the server, leading to a conflict.\"[17] Proposed in an Internet-Draft."
    Some(429) =>
      "The user has sent too many requests in a given amount of time. Intended for use with rate limiting schemes. Proposed in an Internet-Draft."
    Some(431) =>
      "The server is unwilling to process the request because either an individual header field, or all the header fields collectively, are too large. Proposed in an Internet-Draft."
    Some(444) =>
      "An nginx HTTP server extension. The server returns no information to the client and closes the connection (useful as a deterrent for malware)."
    Some(449) =>
      "A Microsoft extension. The request should be retried after performing the appropriate action."
    Some(450) =>
      "A Microsoft extension. This error is given when Windows Parental Controls are turned on and are blocking access to the given webpage."
    Some(499) =>
      "An Nginx HTTP server extension. This code is introduced to log the case when the connection is closed by client while HTTP server is processing its request, making server unable to send the HTTP header back."
    Some(500) =>
      "A generic error message, given when no more specific message is suitable."
    Some(501) =>
      "The server either does not recognise the request method, or it lacks the ability to fulfill the request."
    Some(502) =>
      "The server was acting as a gateway or proxy and received an invalid response from the upstream server."
    Some(503) =>
      "The server is currently unavailable (because it is overloaded or down for maintenance). Generally, this is a temporary state."
    Some(504) =>
      "The server was acting as a gateway or proxy and did not receive a timely response from the upstream server."
    Some(505) =>
      "The server does not support the HTTP protocol version used in the request."
    Some(506) =>
      "Transparent content negotiation for the request results in a circular reference.[21]"
    Some(507) =>
      "The server is unable to store the representation needed to complete the request."
    Some(508) =>
      "The server detected an infinite loop while processing the request (sent in lieu of 208)."
    Some(509) =>
      "This status code, while used by many servers, is not specified in any RFCs."
    Some(510) =>
      "Further extensions to the request are required for the server to fulfill it.[22]"
    Some(511) =>
      "The client needs to authenticate to gain network access. Intended for use by intercepting proxies used to control access to the network (e.g. \"captive portals\" used to require agreement to Terms of Service before granting full Internet access via a Wi-Fi hotspot). Proposed in an Internet-Draft."
    Some(598) =>
      "This status code is not specified in any RFCs, but is used by some HTTP proxies to signal a network read timeout behind the proxy to a client in front of the proxy."
    Some(599) =>
      "This status code is not specified in any RFCs, but is used by some HTTP proxies to signal a network connect timeout behind the proxy to a client in front of the proxy."
    _ => ""
  }
}
