<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet xmlns:h="http://www.w3.org/1999/xhtml" xmlns:xs="http://www.w3.org/2001/XMLSchema"
    xmlns:xsl="http://www.w3.org/1999/XSL/Transform" exclude-result-prefixes="#all" version="3.0">
    <xsl:mode on-no-match="fail"/>
    <!-- Check that HTML report indicates no verification failures -->
    <xsl:template match="/" as="element(message)?">
        <!-- $failure-text should be 'failed:&#160;' followed by the number of failures -->
        <xsl:variable name="failure-text" as="xs:string"
            select="exactly-one(descendant::h:th[contains-token(@class, 'emphasis')])/string()"/>
        <xsl:variable name="xspec-file" as="xs:string"
            select="exactly-one(//h:body/h:p/text()[. = 'XSpec: ']/following-sibling::h:a)/string()"/>
        <xsl:if test="replace($failure-text, '^failed:&#160;', '') ne '0'">
            <message>
                <xsl:value-of select="concat($xspec-file, ' ', $failure-text)"/>
            </message>
        </xsl:if>
    </xsl:template>
</xsl:stylesheet>
